# ==============================================================
# Jaay · Tests HORS LIGNE : chaque vendeuse a son code et ne voit que SES fiches
# moto simule DynamoDB et S3 en mémoire (aucun appel à AWS).
# Lancer depuis la racine du dépôt :
#   pip install boto3 pytest moto
#   python -m pytest tests/test_vendeuses.py -v
# ==============================================================
import hashlib
import importlib.util
import json
from pathlib import Path

import pytest

boto3 = pytest.importorskip("boto3")
moto = pytest.importorskip("moto")
RACINE = Path(__file__).resolve().parents[1]
NOUVEAU = "20261221-081500-cccccc"          # un n° de dépôt comme ceux de la Lambda dépôt
DE_FATOU = "20261221-080000-aaaaaa"
SANS_NOM = "20261221-080000-bbbbbb"


def empreinte(code):
    return hashlib.sha256(code.encode("utf-8")).hexdigest()


@pytest.fixture
def monde(monkeypatch):
    """Deux tables, un bucket, 2 vendeuses (Awa, Fatou) et 4 fiches, puis la Lambda rédaction."""
    # Faux identifiants et faux code de la coopérative, pour ce test seulement
    for cle, valeur in {"AWS_DEFAULT_REGION": "eu-west-1", "AWS_ACCESS_KEY_ID": "test",
                        "AWS_SECRET_ACCESS_KEY": "test", "CODE_VENDEUSE": "code-cooperative"}.items():
        monkeypatch.setenv(cle, valeur)
    with moto.mock_aws():
        ddb = boto3.resource("dynamodb", region_name="eu-west-1")
        for nom, cle in (("jaay-produits", "id"), ("jaay-vendeuses", "empreinte")):
            ddb.create_table(TableName=nom, KeySchema=[{"AttributeName": cle, "KeyType": "HASH"}],
                             AttributeDefinitions=[{"AttributeName": cle, "AttributeType": "S"}],
                             BillingMode="PAY_PER_REQUEST")
        s3 = boto3.client("s3", region_name="eu-west-1")
        s3.create_bucket(Bucket="jaay-photos-2612", CreateBucketConfiguration={"LocationConstraint": "eu-west-1"})
        vendeuses = ddb.Table("jaay-vendeuses")
        vendeuses.put_item(Item={"empreinte": empreinte("code-awa-1"), "nom": "Awa"})
        vendeuses.put_item(Item={"empreinte": empreinte("code-fatou-2"), "nom": "Fatou"})
        produits = ddb.Table("jaay-produits")
        produits.put_item(Item={"id": "p001", "produit": "Bissap", "statut": "publie", "vendeuse": "Awa"})
        produits.put_item(Item={"id": "p002", "produit": "Wax", "statut": "publie", "vendeuse": "Fatou"})
        produits.put_item(Item={"id": DE_FATOU, "statut": "brouillon", "vendeuse": "Fatou",
                                "photo": f"entrees/{DE_FATOU}/photo.jpg"})
        produits.put_item(Item={"id": SANS_NOM, "statut": "brouillon", "photo": f"entrees/{SANS_NOM}/photo.jpg"})
        spec = importlib.util.spec_from_file_location("redaction_v", RACINE / "lambdas" / "redaction" / "lambda_function.py")
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)

        def appel(**corps):
            rep = module.lambda_handler({"body": json.dumps(corps)}, None)
            return rep["statusCode"], json.loads(rep["body"])
        yield appel, produits, s3


def test_qui_est_connecte(monde):
    appel, _, _ = monde
    assert appel(action="moi", code="faux")[0] == 403
    assert appel(action="moi", code=" code-awa-1 ") == (200, {"nom": "Awa", "cooperative": False})
    assert appel(action="moi", code="code-cooperative")[1]["cooperative"] is True


def test_chacune_ses_fiches(monde):
    appel, _, _ = monde
    assert [p["id"] for p in appel(action="publies", code="code-awa-1")[1]["publies"]] == ["p001"]
    assert appel(action="lister", code="code-awa-1")[1]["brouillons"] == []
    assert len(appel(action="lister", code="code-cooperative")[1]["brouillons"]) == 2   # la coopérative voit tout


def test_signer_puis_vision(monde):
    appel, produits, _ = monde
    assert appel(action="signer", code="code-awa-1", id=NOUVEAU)[0] == 200
    assert appel(action="signer", code="code-fatou-2", id=NOUVEAU)[0] == 409       # pas le dépôt d'une autre
    assert appel(action="signer", code="code-awa-1", id="../autre")[0] == 400
    # La Lambda vision passe ensuite (même UpdateItem qu'au palier 5) : le nom reste
    produits.update_item(Key={"id": NOUVEAU}, UpdateExpression="SET rayon = :r, statut = if_not_exists(statut, :b)",
                         ExpressionAttributeValues={":r": "épices", ":b": "brouillon"})
    brouillons = appel(action="lister", code="code-awa-1")[1]["brouillons"]
    assert [(b["id"], b["vendeuse"]) for b in brouillons] == [(NOUVEAU, "Awa")]


def test_pas_touche_aux_fiches_des_autres(monde):
    appel, _, _ = monde
    for action in ("rediger", "retirer", "supprimer"):
        assert appel(action=action, code="code-awa-1", id=DE_FATOU)[0] == 404
    assert appel(action="retirer", code="code-awa-1", id="p002")[0] == 404
    assert appel(action="publier", code="code-awa-1", id=SANS_NOM, produit="x", prix=1, unite="kilo",
                 vendeuse="Awa", description="d")[0] == 404


def test_publier_a_son_nom(monde):
    appel, produits, s3 = monde
    appel(action="signer", code="code-awa-1", id=NOUVEAU)
    produits.update_item(Key={"id": NOUVEAU}, UpdateExpression="SET photo = :p, statut = :b",
                         ExpressionAttributeValues={":p": f"entrees/{NOUVEAU}/photo.jpg", ":b": "brouillon"})
    s3.put_object(Bucket="jaay-photos-2612", Key=f"entrees/{NOUVEAU}/photo.jpg", Body=b"photo")
    code, _ = appel(action="publier", code="code-awa-1", id=NOUVEAU, produit="Bissap rouge", prix="1500",
                    unite="kilo", vendeuse="Fatou", description="Beau bissap.")      # elle tente un autre nom
    assert code == 200
    assert produits.get_item(Key={"id": NOUVEAU})["Item"]["vendeuse"] == "Awa"      # le serveur impose le sien
