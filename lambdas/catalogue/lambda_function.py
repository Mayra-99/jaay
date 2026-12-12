# ==============================================================
# Jaay · Palier 4 · Lambda « catalogue »
# Image : le crieur du marché. Quand un client demande « qu'est-ce
# qu'il y a aujourd'hui ? », il lit le cahier (DynamoDB) et annonce
# UNIQUEMENT les produits publiés (pas les brouillons).
# Droits de son rôle : LIRE la table jaay-produits (Scan), rien d'autre.
# ==============================================================
import json
import os
from decimal import Decimal

import boto3  # déjà installé dans Lambda, rien à empaqueter

# Le nom de la table vient d'une variable d'environnement (pas écrit en dur)
TABLE = boto3.resource("dynamodb").Table(os.environ.get("TABLE", "jaay-produits"))


def en_nombre(valeur):
    """DynamoDB rend les nombres en Decimal : on les convertit pour le JSON."""
    if isinstance(valeur, Decimal):
        return int(valeur) if valeur == int(valeur) else float(valeur)
    raise TypeError(f"Type non convertible : {type(valeur)}")


def lambda_handler(event, context):
    # 1. Lire tout le cahier, page par page (Scan rend au plus 1 Mo à la fois)
    produits = []
    reponse = TABLE.scan()
    produits.extend(reponse.get("Items", []))
    while "LastEvaluatedKey" in reponse:
        reponse = TABLE.scan(ExclusiveStartKey=reponse["LastEvaluatedKey"])
        produits.extend(reponse.get("Items", []))

    # 2. Ne garder que ce que les vendeuses ont publié
    publies = [p for p in produits if p.get("statut") == "publie"]
    publies.sort(key=lambda p: p.get("produit", ""))

    # 3. Répondre en JSON (le CORS est géré par l'URL de fonction)
    print(f"catalogue : {len(publies)} publiés sur {len(produits)}")  # visible dans CloudWatch
    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json; charset=utf-8"},
        "body": json.dumps({"produits": publies}, ensure_ascii=False, default=en_nombre),
    }
