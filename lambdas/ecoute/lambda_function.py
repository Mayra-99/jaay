# ==============================================================
# Jaay · Palier 6 · Lambda « écoute » (Jaay écoute)
# Image : l'ÉCRIVAIN PUBLIC du marché. Il travaille en 2 temps :
#  1. un vocal arrive dans entrees/<id>/vocal.xxx  → il le confie à
#     Transcribe (fr-FR + carnet de mots du marché) ;
#  2. Transcribe dépose le texte dans transcriptions/<id>.json → il le
#     lit, en tire PRODUIT, PRIX et UNITÉ, et COMPLÈTE la fiche <id>
#     (UpdateItem : la photo et le rayon du palier 5 restent intacts).
# Droits de son rôle : lire entrees/, lire et écrire transcriptions/,
# lancer Transcribe, mettre à jour jaay-produits, écrire son journal.
# ==============================================================
import difflib
import json
import os
import re
import time
import unicodedata
import urllib.parse

import boto3

S3 = boto3.client("s3")
TRANSCRIBE = boto3.client("transcribe")
TABLE = boto3.resource("dynamodb").Table(os.environ.get("TABLE", "jaay-produits"))
VOCABULAIRE = os.environ.get("VOCABULAIRE", "jaay-marche-fr")  # vide = sans carnet
LANGUE = "fr-FR"

# ---------- Le carnet de l'écrivain : produits connus du marché ----------
PRODUITS = [
    "beurre de karité",
    "pagne wax",
    "pain de singe",
    "bissap",
    "ditakh",
    "madd",
    "bouye",
    "thiouraye",
    "thiakry",
    "mangues",
    "mangue",
    "tomates",
    "oignons",
    "poivre",
    "piment",
    "arachides",
    "karité",
    "wax",
    "bazin",
    "savon",
    "panier",
    "calebasse",
    "gombo",
    "mil",
]

# Unités reconnues -> forme rangée dans la table
UNITES = {
    "kilo": "kilo",
    "kilos": "kilo",
    "kg": "kilo",
    "kilogramme": "kilo",
    "kilogrammes": "kilo",
    "tas": "tas",
    "sachet": "sachet",
    "sachets": "sachet",
    "pot": "pot",
    "pots": "pot",
    "pièce": "pièce",
    "pieces": "pièce",
    "pièces": "pièce",
    "piece": "pièce",
    "unité": "pièce",
    "litre": "litre",
    "litres": "litre",
    "botte": "botte",
    "bottes": "botte",
    "paquet": "paquet",
    "douzaine": "douzaine",
    "bol": "bol",
    "mètre": "mètre",
    "metre": "mètre",
    "pagne": "pagne",
    "yards": "yards",
    "sac": "sac",
    "bouteille": "bouteille",
    "boîte": "boîte",
    "boite": "boîte",
}

# Nombres écrits en lettres (Transcribe écrit parfois « mille cinq cents »)
NOMBRES = {
    "zéro": 0,
    "un": 1,
    "une": 1,
    "deux": 2,
    "trois": 3,
    "quatre": 4,
    "cinq": 5,
    "six": 6,
    "sept": 7,
    "huit": 8,
    "neuf": 9,
    "dix": 10,
    "onze": 11,
    "douze": 12,
    "treize": 13,
    "quatorze": 14,
    "quinze": 15,
    "seize": 16,
    "vingt": 20,
    "trente": 30,
    "quarante": 40,
    "cinquante": 50,
    "soixante": 60,
    "cent": 100,
    "cents": 100,
    "mille": 1000,
}


def sans_accents(texte):
    return "".join(
        c
        for c in unicodedata.normalize("NFD", texte)
        if unicodedata.category(c) != "Mn"
    )


def lettres_en_nombre(mots):
    """« mille cinq cents » -> 1500 ; « sept cent cinquante » -> 750. None si aucun nombre."""
    total, courant, vu = 0, 0, False
    for mot in mots:
        mot = mot.replace("-", " ")
        for m in mot.split():
            if m not in NOMBRES:
                continue
            vu = True
            v = NOMBRES[m]
            if v == 1000:
                total += (courant or 1) * 1000
                courant = 0
            elif v == 100:
                courant = (courant or 1) * 100
            else:
                courant += v
    return total + courant if vu else None


def nombre_en_chiffres(bloc):
    """« 1 500 » -> 1500 ; « 700 750 » (la vendeuse se reprend) -> 750.
    Un espace sépare les milliers seulement si le 1er groupe a 1 ou 2 chiffres
    (1 500, 12 500) ou si la suite est « 000 » (100 000). Sinon ce sont deux
    nombres dits l'un après l'autre : on garde le DERNIER (la correction)."""
    groupes = re.findall(r"\d+", bloc)
    nombres, courant = [], groupes[0]
    for g in groupes[1:]:
        if len(g) == 3 and (len(courant) <= 2 or g == "000"):
            courant += g  # séparateur de milliers
        else:
            nombres.append(courant)
            courant = g
    nombres.append(courant)
    return int(nombres[-1])


def ressemblant(t_plat, seuil=0.75):
    """Cherche, parmi les 3 premiers mots, le produit du carnet le plus ressemblant
    (« bisssap » -> bissap, « thouraï » -> thiouraye). None si rien d'assez proche."""
    mots = re.findall(r"[a-z]+", t_plat)[:3]
    candidats = [m for m in mots if len(m) >= 3]
    candidats += [a + b for a, b in zip(mots, mots[1:])]  # « pine wax » -> « pinewax »
    meilleur, score = None, seuil
    for c in candidats:
        for p in PRODUITS:
            r = difflib.SequenceMatcher(
                None, c, sans_accents(p).replace(" ", "")
            ).ratio()
            if r >= score:
                meilleur, score = p, r
    return meilleur


def extraire(texte):
    """Du texte transcrit, tirer produit, prix (F CFA) et unité. Ce qui manque reste None."""
    t = texte.lower().replace("’", "'")
    t_plat = sans_accents(t)

    # 1. Le produit : d'abord un produit connu du carnet, sinon le début de la phrase
    # (le plus tôt dans la phrase ; à égalité, le plus long : « pagne wax » plutôt que « wax »)
    trouves = []
    for p in PRODUITS:
        m = re.search(r"\b" + re.escape(sans_accents(p)) + r"\b", t_plat)
        if m:
            trouves.append((m.start(), -len(p), p))
    produit = min(trouves)[2] if trouves else None
    if (
        produit is None
    ):  # mot mal entendu (« bisssap », « pinewax ») : le plus ressemblant
        produit = ressemblant(t_plat)
    if produit is None:
        debut = re.split(r"[,.]|\d| à | a | mille | cent", t)[0]
        debut = re.split(r" de | du | des ", debut)[0].strip()
        produit = debut or None

    # 2. Le prix : en chiffres (« 1500 », « 1 500 ») ou en lettres, juste avant « franc(s) / f / cfa »
    prix = None
    m = re.search(r"(\d[\d\s.]*)\s*(?:francs?|f\b|fcfa|cfa)", t)
    if m:
        prix = nombre_en_chiffres(m.group(1))
    else:
        m = re.search(r"((?:[a-zéè\-]+\s+){1,6})(?:francs?|fcfa|cfa)\b", t)
        if m:
            prix = lettres_en_nombre(m.group(1).split())
    if prix is None:  # pas de « francs » : premier nombre trouvé
        m = re.search(r"\d[\d\s.]*\d|\d", t)
        if m:
            prix = int(re.sub(r"\D", "", m.group(0)))

    # 3. L'unité : « le kilo », « la pièce », « par sachet »… (sinon le 1er mot d'unité trouvé)
    unite = None
    m = re.search(
        r"\b(?:le|la|l'|les|par|du|au|un|une)\s*([a-zéèêîô]+)",
        t[t.find("franc") :] if "franc" in t else t,
    )
    if m and m.group(1) in UNITES:
        unite = UNITES[m.group(1)]
    if unite is None:
        for mot in re.findall(r"[a-zéèêîô]+", t):
            if mot in UNITES:
                unite = UNITES[mot]
                break
    return {"produit": produit, "prix": prix, "unite": unite}


def lancer_transcription(bucket, cle, depot_id):
    """Temps 1 : confier le vocal à Transcribe. Le résultat ira dans transcriptions/<id>.json."""
    nom_tache = f"jaay-{depot_id}-{int(time.time())}"  # un nom unique par essai
    reglages = {"VocabularyName": VOCABULAIRE} if VOCABULAIRE else {}
    TRANSCRIBE.start_transcription_job(
        TranscriptionJobName=nom_tache,
        LanguageCode=LANGUE,
        Media={"MediaFileUri": f"s3://{bucket}/{cle}"},
        OutputBucketName=bucket,
        OutputKey=f"transcriptions/{depot_id}.json",
        Settings=reglages,
        Tags=[{"Key": "Projet", "Value": "jaay"}],
    )
    TABLE.update_item(
        Key={"id": depot_id},
        UpdateExpression="SET vocal = :v, statut = if_not_exists(statut, :b)",
        ExpressionAttributeValues={":v": cle, ":b": "brouillon"},
    )
    print(
        json.dumps(
            {
                "temps": 1,
                "depot": depot_id,
                "tache": nom_tache,
                "vocabulaire": VOCABULAIRE,
            }
        )
    )


def lire_transcription(bucket, cle):
    """Temps 2 : lire le texte, extraire, compléter la fiche."""
    depot_id = cle.split("/")[-1].rsplit(".", 1)[0]  # transcriptions/<id>.json -> <id>
    resultat = json.loads(S3.get_object(Bucket=bucket, Key=cle)["Body"].read())
    texte = (
        resultat["results"]["transcripts"][0]["transcript"]
        if resultat["results"]["transcripts"]
        else ""
    )
    infos = extraire(texte)

    morceaux, valeurs = ["transcription = :t", "statut = if_not_exists(statut, :b)"], {
        ":t": texte,
        ":b": "brouillon",
    }
    for champ in ("produit", "prix", "unite"):  # on n'écrit que ce qu'on a trouvé
        if infos[champ] is not None:
            morceaux.append(f"{champ} = :{champ}")
            valeurs[f":{champ}"] = infos[champ]
    TABLE.update_item(
        Key={"id": depot_id},
        UpdateExpression="SET " + ", ".join(morceaux),
        ExpressionAttributeValues=valeurs,
    )
    print(
        json.dumps(
            {"temps": 2, "depot": depot_id, "texte": texte, **infos}, ensure_ascii=False
        )
    )


def lambda_handler(event, context):
    for enregistrement in event.get("Records", []):
        bucket = enregistrement["s3"]["bucket"]["name"]
        cle = urllib.parse.unquote_plus(enregistrement["s3"]["object"]["key"])
        if cle.startswith("entrees/") and "/vocal." in cle:
            lancer_transcription(bucket, cle, cle.split("/")[1])
        elif cle.startswith("transcriptions/") and cle.endswith(".json"):
            lire_transcription(bucket, cle)
        else:
            print(f"ignoré : {cle}")
    return {"ok": True}
