# ==============================================================
# Jaay · Palier 5 · Lambda « vision » (Jaay voit)
# Image : le CONTRÔLEUR du marché. Dès qu'une photo arrive dans
# entrees/, il la regarde avec les yeux de Rekognition, dit dans quel
# RAYON elle va, et crée une fiche BROUILLON dans le cahier.
# Une photo sans produit (un mur, le ciel) ou choquante est SIGNALÉE.
# Droits de son rôle : lire entrees/, appeler Rekognition, mettre à
# jour la table jaay-produits, écrire son journal. Rien d'autre.
# ==============================================================
import json
import os
import urllib.parse
from decimal import Decimal

import boto3

REKO = boto3.client("rekognition")
TABLE = boto3.resource("dynamodb").Table(os.environ.get("TABLE", "jaay-produits"))

# Seuils (à justifier à l'oral, voir docs/couts.md et le tableau des 10 photos)
SEUIL_ETIQUETTE = float(os.environ.get("SEUIL_ETIQUETTE", "70"))   # on ignore les étiquettes moins sûres
SEUIL_MODERATION = float(os.environ.get("SEUIL_MODERATION", "60"))  # prudence : on signale tôt

# Table de correspondance : étiquette Rekognition (anglais) -> rayon de Jaay
# Volontairement SANS les étiquettes trop générales (Food, Wood, Bowl, Market, Table…) :
# elles apparaissent sur presque toutes les photos et fausseraient le vote.
CORRESPONDANCE = {
    "fruits et légumes": ["Fruit", "Vegetable", "Produce", "Mango", "Banana", "Orange", "Citrus Fruit",
                          "Tomato", "Bell Pepper", "Onion", "Potato", "Sweet Potato", "Cabbage",
                          "Lettuce", "Carrot", "Okra", "Eggplant", "Apple", "Lemon", "Lime", "Papaya",
                          "Pineapple", "Watermelon", "Melon", "Avocado", "Coconut", "Leafy Green Vegetable"],
    "épices": ["Spice", "Seasoning", "Herb", "Herbs", "Powder", "Dried Fruit", "Raisin", "Seed", "Grain",
               "Bean", "Nut", "Peanut", "Clove", "Cinnamon", "Ginger", "Chili", "Hibiscus", "Flower Petal",
               "Turmeric", "Curry",
               # Tâche 3 : au marché Tilène, la fleur vendue est le bissap (hibiscus séché) ;
               # Rekognition l'a vu comme « Flower / Petal / Rose ». Le poivre vu comme « Pepper ».
               "Flower", "Petal", "Pepper"],
    "tissus": ["Textile", "Fabric", "Clothing", "Apparel", "Pattern", "Scarf", "Shawl", "Dress", "Linen",
               "Velvet", "Silk", "Tie Dye", "Batik", "Quilt", "Rug"],
    "artisanat": ["Basket", "Woven", "Wicker", "Handicraft", "Craft", "Pottery", "Vase",
                  "Sculpture", "Art", "Bead", "Jewelry", "Accessories", "Bracelet", "Necklace", "Bag",
                  "Handbag", "Leather", "Mask", "Figurine", "Calabash"],
    "cosmétiques": ["Cosmetics", "Bottle", "Lotion", "Cream", "Soap", "Perfume", "Lipstick", "Shampoo",
                    "Beauty", "Ointment", "Shea", "Jar", "Oil"],
}
# Tâche 3 : les étiquettes « catégorie » (Fruit, Vegetable, Produce) sont presque toujours là
# dès qu'il y a un végétal : elles ne comptent que pour MOITIÉ. Un mot précis (Pepper, Mango…)
# pèse donc plus que deux mots vagues. Constaté sur le poivre : Produce 96 + Vegetable 86 battait Pepper 86.
POIDS_GENERIQUE = 0.5
GENERIQUES = {"fruit", "vegetable", "produce"}

# Inverser : étiquette -> rayon (une étiquette n'appartient qu'à un rayon)
RAYON_DE = {etiq.lower(): rayon for rayon, etiquettes in CORRESPONDANCE.items() for etiq in etiquettes}


def proposer_rayon(etiquettes):
    """Additionne la confiance des étiquettes reconnues (mots vagues à moitié) ; le rayon le plus fort gagne."""
    scores = {}
    for e in etiquettes:
        noms = [e["Name"]] + [p["Name"] for p in e.get("Parents", [])]   # « Mango » a pour parent « Fruit »
        for nom in noms:
            rayon = RAYON_DE.get(nom.lower())
            if rayon:
                poids = POIDS_GENERIQUE if nom.lower() in GENERIQUES else 1.0
                scores[rayon] = scores.get(rayon, 0) + e["Confidence"] * poids
                break                                                        # 1 vote par étiquette
    if not scores:
        return None, 0, scores
    rayon = max(scores, key=scores.get)
    return rayon, round(scores[rayon], 1), scores


def lambda_handler(event, context):
    for enregistrement in event.get("Records", []):
        bucket = enregistrement["s3"]["bucket"]["name"]
        cle = urllib.parse.unquote_plus(enregistrement["s3"]["object"]["key"])   # entrees/<id>/photo.jpg
        if "/photo." not in cle:
            print(f"ignoré (pas une photo) : {cle}")
            continue
        depot_id = cle.split("/")[1]
        image = {"S3Object": {"Bucket": bucket, "Name": cle}}

        # 1. Les yeux : que voit-on ? (étiquettes) et est-ce acceptable ? (modération)
        labels = REKO.detect_labels(Image=image, MaxLabels=15, MinConfidence=SEUIL_ETIQUETTE)["Labels"]
        moderation = REKO.detect_moderation_labels(Image=image, MinConfidence=SEUIL_MODERATION)["ModerationLabels"]

        # 2. Le rayon
        rayon, score, scores = proposer_rayon(labels)
        if moderation:
            signalement = "contenu inapproprié : " + ", ".join(m["Name"] for m in moderation)
        elif rayon is None:
            signalement = "aucun produit reconnaissable"
        else:
            signalement = ""

        # 3. La fiche brouillon (UpdateItem : le palier 6 complétera la même fiche)
        TABLE.update_item(
            Key={"id": depot_id},
            UpdateExpression=("SET photo = :photo, rayon = :rayon, etiquettes = :etiq, "
                              "score_rayon = :score, signalement = :signal, "
                              "statut = if_not_exists(statut, :brouillon)"),
            ExpressionAttributeValues={
                ":photo": cle,
                ":rayon": rayon or "à vérifier",
                ":etiq": [f"{l['Name']} {round(l['Confidence'])}%" for l in labels[:8]],
                ":score": Decimal(str(score)),
                ":signal": signalement,
                ":brouillon": "brouillon",
            },
        )
        # Journal CloudWatch : les coulisses de la démo
        print(json.dumps({"depot": depot_id, "rayon": rayon, "score": score, "scores": scores,
                          "etiquettes": [(l["Name"], round(l["Confidence"], 1)) for l in labels],
                          "moderation": [m["Name"] for m in moderation], "signalement": signalement},
                         ensure_ascii=False))
    return {"ok": True}
