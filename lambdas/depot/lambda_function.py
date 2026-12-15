# ==============================================================
# Jaay · Palier 4 · Lambda « dépôt »
# Image : le gardien de l'entrepôt. Il ne laisse pas la vendeuse
# entrer avec sa propre clé : il lui donne un TICKET valable 5 minutes
# (URL présignée) qui ouvre UNE seule case : entrees/<id>/photo.jpg
# ou entrees/<id>/vocal.m4a, et refuse les fichiers de plus de 10 Mo.
# Droits de son rôle : ÉCRIRE dans entrees/ du bucket photos, rien d'autre.
# ==============================================================
import json
import os
import uuid
from datetime import datetime, timezone

import boto3
from botocore.config import Config

REGION = os.environ.get("AWS_REGION", "eu-west-1")
BUCKET = os.environ.get("BUCKET", "jaay-photos-2612")
DUREE = 300                      # le ticket expire au bout de 5 minutes
TAILLE_MAX = 10 * 1024 * 1024    # 10 Mo maximum par fichier

# Extensions acceptées (on refuse tout le reste : pas de .exe déguisé)
EXT_PHOTO = {"jpg", "jpeg", "png", "webp", "heic"}
EXT_VOCAL = {"m4a", "mp3", "ogg", "webm", "wav", "aac", "amr", "opus"}

# Adresse RÉGIONALE de S3 (Irlande) : sinon le navigateur est redirigé et le dépôt échoue
S3 = boto3.client(
    "s3",
    region_name=REGION,
    endpoint_url=f"https://s3.{REGION}.amazonaws.com",
    config=Config(signature_version="s3v4", s3={"addressing_style": "virtual"}),
)


def reponse(code, corps):
    return {
        "statusCode": code,
        "headers": {"Content-Type": "application/json; charset=utf-8"},
        "body": json.dumps(corps, ensure_ascii=False),
    }


def ticket(cle):
    """Fabrique un ticket de dépôt (POST présigné) pour UNE clé précise."""
    return S3.generate_presigned_post(
        Bucket=BUCKET,
        Key=cle,
        Conditions=[["content-length-range", 1, TAILLE_MAX]],
        ExpiresIn=DUREE,
    )


def lambda_handler(event, context):
    params = event.get("queryStringParameters") or {}
    ext_photo = (params.get("photo") or "jpg").lower().lstrip(".")
    ext_vocal = (params.get("vocal") or "m4a").lower().lstrip(".")
    if ext_photo not in EXT_PHOTO or ext_vocal not in EXT_VOCAL:
        return reponse(400, {"erreur": "format refusé", "photo": sorted(EXT_PHOTO), "vocal": sorted(EXT_VOCAL)})

    # Un identifiant unique par dépôt : date + 6 caractères au hasard
    depot_id = datetime.now(timezone.utc).strftime("%Y%m%d-%H%M%S") + "-" + uuid.uuid4().hex[:6]
    photo = ticket(f"entrees/{depot_id}/photo.{ext_photo}")
    vocal = ticket(f"entrees/{depot_id}/vocal.{ext_vocal}")

    print(f"depot : tickets créés pour {depot_id}")  # visible dans CloudWatch
    return reponse(200, {"id": depot_id, "expire_en_secondes": DUREE, "photo": photo, "vocal": vocal})
