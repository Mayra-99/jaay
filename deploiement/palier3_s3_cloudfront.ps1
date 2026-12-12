✅ aac6395 est poussé : la fiche CloudFront est sur GitHub. Il ne manque plus que le script. Le téléchargement ne marche pas sur ce PC, alors on le crée à la main dans VS Code, par copier-coller.

1. Dans PowerShell :

code deploiement\palier3_s3_cloudfront.ps1
VS Code ouvre un fichier vide.

2. Copie tout le bloc ci-dessous (avec le bouton « copier » du bloc), colle-le dans VS Code, puis fais Ctrl + S. J’ai mis en commentaire (#) les 3 lignes qui résilient le serveur, pour que personne ne les lance par erreur avant le 14 déc.

# ==============================================================
# Jaay · Palier 3 · La vitrine quitte le serveur : S3 + CloudFront
# Pilote : Fallou. À lancer DEPUIS LA RACINE DU DÉPÔT, bloc par bloc
# (copier-coller un bloc, lire la réponse, puis passer au suivant).
#
# Image : on ferme la boutique louée (EC2). On range la page et les
# photos dans deux ENTREPÔTS FERMÉS À CLÉ (S3). Seuls les LIVREURS
# CloudFront ont la clé (OAC) et apportent la page au client en HTTPS.
#
# DÉJÀ LANCÉ le 12/12/2026 par Fallou : OAC E1DGGOROU0BU3K, distribution
# E11ZMJCJA4GY41 (https://d12cy4o9uyoqnf.cloudfront.net). Ne pas relancer les
# blocs 3 et 4 : ils créeraient une 2e clé et une 2e distribution.
# ==============================================================

$env:AWS_PROFILE = "jaay"
$env:AWS_REGION  = "eu-west-1"
# Piège du palier 2 : la CLI Windows lit les fichiers file:// en cp1252 → on force l'UTF-8
$env:AWS_CLI_FILE_ENCODING = "UTF-8"
$suffixe = "2612"                       # même suffixe que jaay-test-refus-2612
$site    = "jaay-site-$suffixe"         # entrepôt 1 : la page du site
$photos  = "jaay-photos-$suffixe"       # entrepôt 2 : les photos des produits
$compte  = aws sts get-caller-identity --query Account --output text
$utf8    = New-Object System.Text.UTF8Encoding($false)   # pour écrire du JSON sans BOM

# ---------- 1. Les deux entrepôts S3 (privés, chiffrés) ----------
foreach ($b in @($site, $photos)) {
  # Créer le compartiment en Irlande
  aws s3api create-bucket --bucket $b --create-bucket-configuration LocationConstraint=eu-west-1
  # Fermer toutes les portes publiques (déjà le cas par défaut, on le rend explicite)
  aws s3api put-public-access-block --bucket $b --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"
  # Chiffrement : depuis 2023, AWS chiffre AUTOMATIQUEMENT tout nouveau compartiment
  # (SSE-S3, AES256). Rien à faire : on le vérifie plus bas avec get-bucket-encryption.
  # Étiquette du projet pour la facture
  aws s3api put-bucket-tagging --bucket $b --tagging 'TagSet=[{Key=Projet,Value=jaay}]'
}
# Garder les anciennes versions des photos (si on écrase une photo par erreur)
aws s3api put-bucket-versioning --bucket $photos --versioning-configuration Status=Enabled

# Vérifications (captures pour la preuve)
aws s3api get-bucket-encryption   --bucket $photos
aws s3api get-bucket-versioning   --bucket $photos
aws s3api get-public-access-block --bucket $photos

# ---------- 2. Ranger la page et les photos ----------
aws s3 cp vitrine\index.html "s3://$site/index.html" --content-type "text/html; charset=utf-8"
# Les 5 photos (bissap.jpg, mangues.jpg, wax.jpg, panier.jpg, karite.jpg) vont sous photos/
aws s3 sync donnees_test\photos_vitrine "s3://$photos/photos/" --content-type "image/jpeg"

# ---------- 3. La clé des livreurs : OAC ----------
$oac = aws cloudfront create-origin-access-control --origin-access-control-config "Name=jaay-oac,Description=Jaay S3,SigningProtocol=sigv4,SigningBehavior=always,OriginAccessControlOriginType=s3" --query "OriginAccessControl.Id" --output text
$oac   # doit afficher un identifiant (ex. E2ABC...)

# ---------- 4. Les livreurs : distribution CloudFront ----------
# Politique de cache gérée par AWS « CachingOptimized »
$cache = "658327ea-f89d-4fab-a63d-7e88639e58f6"
$config = @"
{
  "DistributionConfig": {
    "CallerReference": "jaay-palier3-$(Get-Date -Format yyyyMMddHHmmss)",
    "Comment": "Jaay vitrine palier 3",
    "Enabled": true,
    "DefaultRootObject": "index.html",
    "PriceClass": "PriceClass_100",
    "Origins": { "Quantity": 2, "Items": [
      { "Id": "site",   "DomainName": "$site.s3.eu-west-1.amazonaws.com",
        "S3OriginConfig": { "OriginAccessIdentity": "" }, "OriginAccessControlId": "$oac" },
      { "Id": "photos", "DomainName": "$photos.s3.eu-west-1.amazonaws.com",
        "S3OriginConfig": { "OriginAccessIdentity": "" }, "OriginAccessControlId": "$oac" }
    ]},
    "DefaultCacheBehavior": { "TargetOriginId": "site",
      "ViewerProtocolPolicy": "redirect-to-https", "CachePolicyId": "$cache" },
    "CacheBehaviors": { "Quantity": 1, "Items": [
      { "PathPattern": "/photos/*", "TargetOriginId": "photos",
        "ViewerProtocolPolicy": "redirect-to-https", "CachePolicyId": "$cache" }
    ]}
  },
  "Tags": { "Items": [ { "Key": "Projet", "Value": "jaay" } ] }
}
"@
[IO.File]::WriteAllText((Join-Path $PWD "deploiement\cloudfront_palier3.json"), $config, $utf8)
$dist = aws cloudfront create-distribution-with-tags --distribution-config-with-tags file://deploiement/cloudfront_palier3.json --query "Distribution.[Id,DomainName]" --output text
$dist                          # 2 valeurs : l'ID et l'adresse xxxx.cloudfront.net
$distId = ($dist -split "\s+")[0]

# ---------- 5. Dire aux entrepôts : « seuls CES livreurs peuvent entrer » ----------
foreach ($b in @($site, $photos)) {
  $politique = @"
{
  "Version": "2012-10-17",
  "Statement": [{
    "Sid": "LectureSeulementParNotreCloudFront",
    "Effect": "Allow",
    "Principal": { "Service": "cloudfront.amazonaws.com" },
    "Action": "s3:GetObject",
    "Resource": "arn:aws:s3:::$b/*",
    "Condition": { "StringEquals": { "AWS:SourceArn": "arn:aws:cloudfront::$($compte):distribution/$distId" } }
  }]
}
"@
  [IO.File]::WriteAllText((Join-Path $PWD "iam\politique-s3-$($b -replace "-$suffixe",'').json"), $politique, $utf8)
  aws s3api put-bucket-policy --bucket $b --policy "file://iam/politique-s3-$($b -replace "-$suffixe",'').json"
}

# Attendre que les livreurs soient en place (5 à 15 min)
aws cloudfront wait distribution-deployed --id $distId

# ---------- 6. La preuve ----------
# a) Ouvrir sur un téléphone : https://xxxx.cloudfront.net  (cadenas HTTPS)
# b) L'adresse directe d'une photo dans S3 doit répondre AccessDenied :
#    https://jaay-photos-2612.s3.eu-west-1.amazonaws.com/photos/bissap.jpg
# c) L'instance EC2 n'existe plus (bloc 7)

# ---------- 7. Fermer la boutique pour de bon : résilier EC2 ----------
# ⚠️ PAS AVANT LA REVUE DU 14 DÉC : le palier 2 est tamponné en montrant cette instance allumée.
# On la résilie APRÈS ce tampon, devant l'intervenant, comme preuve du palier 3.
# Les 3 lignes ci-dessous sont en commentaire (#) exprès : on enlève le # le 14 déc.
# (Si elle disparaît trop tôt : deploiement/palier2_ec2.ps1 permet de la recréer.)
# aws ec2 terminate-instances --instance-ids i-0a3d7a9f0b498f271
# aws ec2 wait instance-terminated --instance-ids i-0a3d7a9f0b498f271
# aws ec2 delete-security-group --group-name jaay-web-sg
# Plus aucune instance « running » ou « stopped » : on doit voir une liste vide
aws ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopping,stopped --query "Reservations[].Instances[].InstanceId"
# Le rôle jaay-ec2-ssm sera supprimé par le script de nettoyage final.