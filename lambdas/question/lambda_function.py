# ==============================================================
# Jaay · Assistant · Lambda « question vocale »
# Image : l'ÉCRIVAIN PUBLIC au guichet. La cliente parle, il écoute
# l'enregistrement en entier, l'écrit, puis lui rend le papier.
#  1. le navigateur envoie l'enregistrement (POST JSON, audio en base64) ;
#  2. on le pose dans questions/<id>.<ext> (privé) ;
#  3. Transcribe l'écrit en fr-FR avec le carnet du marché (jaay-marche-fr :
#     bissap, ditakh, thiakry…) ;
#  4. on attend le texte, on le renvoie, et on EFFACE le son et le texte
#     (on ne garde pas la voix des clientes).
# Aucune notification S3 ne regarde questions/ : pas de fiche créée.
#
# MODE APPEL : {"action": "parler", "texte": "..."} renvoie la réponse de
# l'assistant LUE À VOIX HAUTE par Amazon Polly (voix française neuronale, mp3).
#
# MODE EN DIRECT (plus rapide) : {"action": "direct"} renvoie une adresse
# wss:// signée (valable 5 min) vers Transcribe Streaming. Le navigateur y
# envoie la voix PENDANT qu'on parle et reçoit le texte au fur et à mesure.
# La voix ne passe pas par S3. Le mode « enregistrement » ci-dessus reste
# la roue de secours si le direct échoue.
# Droits du rôle : questions/ seulement + Transcribe + Polly + son journal.
# ==============================================================
import base64
import json
import os
import time
import uuid

import boto3
from botocore.auth import SigV4QueryAuth
from botocore.awsrequest import AWSRequest

REGION = os.environ.get("AWS_REGION", "eu-west-1")
BUCKET = os.environ.get("BUCKET", "jaay-photos-2612")
VOCABULAIRE = os.environ.get("VOCABULAIRE", "jaay-marche-fr")   # vide = sans carnet
LANGUE = "fr-FR"
TAILLE_MAX = 3 * 1024 * 1024          # 3 Mo : ~1 min de voix, largement assez pour une question
VOIX = os.environ.get("VOIX", "Lea")  # voix française de Polly (neuronale)
TEXTE_MAX = 600                       # caractères lus au plus (les réponses font 2-3 phrases)
ATTENTE_MAX = 50                      # secondes d'attente de Transcribe (la Lambda a 60 s)

S3 = boto3.client("s3", region_name=REGION)
TRANSCRIBE = boto3.client("transcribe", region_name=REGION)
POLLY = boto3.client("polly", region_name=REGION)

# Format envoyé par le navigateur -> format compris par Transcribe
FORMATS = {"webm": "webm", "ogg": "ogg", "mp4": "mp4", "m4a": "m4a", "mp3": "mp3", "wav": "wav", "flac": "flac", "amr": "amr"}


def reponse(code, corps):
    return {"statusCode": code,
            "headers": {"Content-Type": "application/json; charset=utf-8"},
            "body": json.dumps(corps, ensure_ascii=False)}


def adresse_directe():
    """Adresse wss:// signée avec les droits du rôle (SigV4 dans l'adresse, 5 min)."""
    hote = f"transcribestreaming.{REGION}.amazonaws.com:8443"
    params = {"language-code": LANGUE, "media-encoding": "pcm", "sample-rate": "16000"}
    if VOCABULAIRE:
        params["vocabulary-name"] = VOCABULAIRE
    requete = AWSRequest(method="GET", url=f"https://{hote}/stream-transcription-websocket", params=params)
    SigV4QueryAuth(boto3.Session().get_credentials().get_frozen_credentials(), "transcribe", REGION,
                   expires=300).add_auth(requete)
    requete = requete.prepare()
    return requete.url.replace("https://", "wss://", 1)


def parler(texte):
    """La réponse de l'assistant lue par Polly : mp3 renvoyé en base64."""
    texte = str(texte or "").strip()[:TEXTE_MAX]
    if not texte:
        return reponse(400, {"erreur": "rien à dire"})
    voix = POLLY.synthesize_speech(Engine="neural", VoiceId=VOIX, LanguageCode="fr-FR",
                                   OutputFormat="mp3", SampleRate="24000", Text=texte)
    son = voix["AudioStream"].read()
    print(json.dumps({"action": "parler", "caracteres": len(texte), "octets": len(son)}, ensure_ascii=False))
    return reponse(200, {"audio": base64.b64encode(son).decode("ascii"), "format": "mp3", "caracteres": len(texte)})


def lambda_handler(event, context):
    # 1. Lire ce que le navigateur envoie (on ne fait confiance à rien)
    try:
        brut = event.get("body") or "{}"
        if event.get("isBase64Encoded"):
            brut = base64.b64decode(brut).decode("utf-8")
        corps = json.loads(brut)
        if corps.get("action") == "direct":
            return reponse(200, {"url": adresse_directe(), "frequence": 16000})
        if corps.get("action") == "parler":
            return parler(corps.get("texte"))
        audio = base64.b64decode(corps.get("audio", ""), validate=True)
    except (ValueError, json.JSONDecodeError):
        return reponse(400, {"erreur": "enregistrement illisible"})
    ext = str(corps.get("format", "")).lower()
    if ext not in FORMATS:
        return reponse(400, {"erreur": "format audio non pris en charge"})
    if not 1000 <= len(audio) <= TAILLE_MAX:
        return reponse(400, {"erreur": "enregistrement trop court ou trop long"})

    ident = time.strftime("%Y%m%d-%H%M%S") + "-" + uuid.uuid4().hex[:6]
    cle_son, cle_texte, tache = f"questions/{ident}.{ext}", f"questions/{ident}.json", f"jaay-question-{ident}"
    debut = time.time()
    try:
        # 2. Poser le son (privé, dans le bucket des photos mais hors des dossiers surveillés)
        S3.put_object(Bucket=BUCKET, Key=cle_son, Body=audio)

        # 3. Confier le son à Transcribe
        reglages = {"VocabularyName": VOCABULAIRE} if VOCABULAIRE else {}
        TRANSCRIBE.start_transcription_job(
            TranscriptionJobName=tache, LanguageCode=LANGUE, MediaFormat=FORMATS[ext],
            Media={"MediaFileUri": f"s3://{BUCKET}/{cle_son}"},
            OutputBucketName=BUCKET, OutputKey=cle_texte, Settings=reglages)

        # 4. Attendre le texte (en général 5 à 15 s)
        while True:
            etat = TRANSCRIBE.get_transcription_job(TranscriptionJobName=tache)["TranscriptionJob"]
            statut = etat["TranscriptionJobStatus"]
            if statut in ("COMPLETED", "FAILED"):
                break
            if time.time() - debut > ATTENTE_MAX:
                return reponse(504, {"erreur": "la transcription prend trop de temps, réessayez"})
            time.sleep(1.5)
        if statut == "FAILED":
            print(json.dumps({"tache": tache, "echec": etat.get("FailureReason", "")}, ensure_ascii=False))
            return reponse(422, {"erreur": "je n'ai pas pu écouter cet enregistrement"})

        resultat = json.loads(S3.get_object(Bucket=BUCKET, Key=cle_texte)["Body"].read())
        texte = " ".join(t["transcript"] for t in resultat["results"]["transcripts"]).strip()
        secondes = round(time.time() - debut, 1)
        print(json.dumps({"tache": tache, "octets": len(audio), "attente_s": secondes, "texte": texte},
                         ensure_ascii=False))                                   # coulisses CloudWatch
        return reponse(200, {"texte": texte, "attente_s": secondes})
    finally:
        # 5. Ménage immédiat : la voix et le texte ne restent pas sur AWS
        S3.delete_objects(Bucket=BUCKET, Delete={"Objects": [{"Key": cle_son}, {"Key": cle_texte}], "Quiet": True})
        try:
            TRANSCRIBE.delete_transcription_job(TranscriptionJobName=tache)
        except Exception:
            pass
