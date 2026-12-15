# ==============================================================
# Jaay · Palier 5 · Jaay voit : Rekognition
# Pilote : Atou. À lancer DEPUIS LA RACINE DU DÉPÔT, bloc par bloc.
# Chaque commande « create » ne se lance qu'UNE fois.
#
# Image : un CONTRÔLEUR (Lambda vision) attend à l'entrée de
# l'entrepôt. Dès qu'une photo arrive dans entrees/, S3 le prévient
# (notification). Il regarde la photo avec les YEUX de Rekognition,
# choisit le rayon avec la TABLE DE CORRESPONDANCE, et crée une fiche
# BROUILLON dans le cahier. Mur, ciel ou image choquante : SIGNALÉ.
# ==============================================================

$env:AWS_PROFILE = "jaay"
$env:AWS_REGION  = "eu-west-1"
$env:AWS_CLI_FILE_ENCODING = "UTF-8"
[Console]::OutputEncoding = [Text.Encoding]::UTF8     # lire les accents renvoyés par AWS
$utf8   = New-Object System.Text.UTF8Encoding($false)
$photos = "jaay-photos-2612"
$compte = aws sts get-caller-identity --query Account --output text
aws sts get-caller-identity                            # vérifier : ...:user/atou

# ---------- A. Le badge du contrôleur ----------
$roleVis = aws iam create-role --role-name jaay-lambda-vision `
  --assume-role-policy-document file://iam/confiance-lambda.json `
  --tags Key=Projet,Value=jaay --query Role.Arn --output text
aws iam put-role-policy --role-name jaay-lambda-vision --policy-name voir-et-ranger `
  --policy-document file://iam/jaay-lambda-vision.json
$roleVis
Start-Sleep -Seconds 10

# ---------- B. Le contrôleur : Lambda vision ----------
New-Item -ItemType Directory -Force build | Out-Null
Compress-Archive -Path lambdas\vision\lambda_function.py -DestinationPath build\vision.zip -Force
aws lambda create-function --function-name jaay-vision `
  --runtime python3.13 --handler lambda_function.lambda_handler `
  --role $roleVis --zip-file fileb://build/vision.zip `
  --environment "Variables={TABLE=jaay-produits,SEUIL_ETIQUETTE=70,SEUIL_MODERATION=60}" `
  --timeout 30 --memory-size 256 --tags Projet=jaay
aws lambda wait function-active-v2 --function-name jaay-vision

# ---------- C. La sonnette : S3 prévient le contrôleur à chaque photo ----------
# C1. Autoriser S3 (et SEULEMENT notre bucket) à appeler la Lambda
aws lambda add-permission --function-name jaay-vision --statement-id SonnetteS3 `
  --action lambda:InvokeFunction --principal s3.amazonaws.com `
  --source-arn "arn:aws:s3:::$photos" --source-account $compte

# C2. La règle : entrees/ + .jpg/.jpeg/.png (formats lus par Rekognition)
#     ⚠️ Cette commande REMPLACE toutes les notifications du bucket : au palier 6,
#     il faudra AJOUTER les règles du vocal à ce même fichier, pas l'écraser.
$arnVis = "arn:aws:lambda:eu-west-1:$($compte):function:jaay-vision"
$regles = @"
{
  "LambdaFunctionConfigurations": [
    { "Id": "vision-jpg",  "LambdaFunctionArn": "$arnVis", "Events": ["s3:ObjectCreated:*"],
      "Filter": { "Key": { "FilterRules": [ { "Name": "prefix", "Value": "entrees/" }, { "Name": "suffix", "Value": ".jpg" } ] } } },
    { "Id": "vision-jpeg", "LambdaFunctionArn": "$arnVis", "Events": ["s3:ObjectCreated:*"],
      "Filter": { "Key": { "FilterRules": [ { "Name": "prefix", "Value": "entrees/" }, { "Name": "suffix", "Value": ".jpeg" } ] } } },
    { "Id": "vision-png",  "LambdaFunctionArn": "$arnVis", "Events": ["s3:ObjectCreated:*"],
      "Filter": { "Key": { "FilterRules": [ { "Name": "prefix", "Value": "entrees/" }, { "Name": "suffix", "Value": ".png" } ] } } }
  ]
}
"@
[IO.File]::WriteAllText((Join-Path $PWD "deploiement\notifications-s3-photos.json"), $regles, $utf8)
aws s3api put-bucket-notification-configuration --bucket $photos `
  --notification-configuration file://deploiement/notifications-s3-photos.json
aws s3api get-bucket-notification-configuration --bucket $photos --query "LambdaFunctionConfigurations[].Id"

# ---------- D. Premier essai avec une photo de la vitrine ----------
aws s3 cp donnees_test\photos_vitrine\mangues.jpg "s3://$photos/entrees/essai-mangues/photo.jpg"
Start-Sleep -Seconds 10
[IO.File]::WriteAllText((Join-Path $PWD "build\cle.json"), '{"id":{"S":"essai-mangues"}}')
aws dynamodb get-item --table-name jaay-produits --key file://build/cle.json --output json
aws logs tail /aws/lambda/jaay-vision --since 10m      # les coulisses : étiquettes et scores
