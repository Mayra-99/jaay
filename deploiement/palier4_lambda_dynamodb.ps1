# ==============================================================
# Jaay · Palier 4 · Le serveur disparaît : DynamoDB + Lambda
# Pilote : Atou. À lancer DEPUIS LA RACINE DU DÉPÔT, bloc par bloc
# (copier-coller UN bloc, lire la réponse, puis passer au suivant).
# Chaque commande « create » ne se lance qu'UNE fois.
#
# Image : le CAHIER du marché (DynamoDB) remplace la page figée.
# Un CRIEUR (Lambda catalogue) lit le cahier quand un client appelle.
# Un GARDIEN (Lambda dépôt) donne aux vendeuses un TICKET de 5 min
# pour déposer photo + vocal dans entrees/. Chacun porte un BADGE
# (rôle d'exécution) qui n'ouvre QUE sa porte.
# ==============================================================

$env:AWS_PROFILE = "jaay"
$env:AWS_REGION  = "eu-west-1"
$env:AWS_CLI_FILE_ENCODING = "UTF-8"   # piège Windows : la CLI lit file:// en cp1252 sinon
$utf8   = New-Object System.Text.UTF8Encoding($false)
$table  = "jaay-produits"
$photos = "jaay-photos-2612"            # bucket créé par Fallou au palier 3
$site   = "jaay-site-2612"
aws sts get-caller-identity             # vérifier : ...:user/atou

# ---------- A. Le cahier : table DynamoDB + 5 produits ----------
aws dynamodb create-table --table-name $table `
  --attribute-definitions AttributeName=id,AttributeType=S `
  --key-schema AttributeName=id,KeyType=HASH `
  --billing-mode PAY_PER_REQUEST `
  --tags Key=Projet,Value=jaay
aws dynamodb wait table-exists --table-name $table
aws dynamodb batch-write-item --request-items file://deploiement/palier4_produits.json
aws dynamodb scan --table-name $table --select COUNT      # doit afficher "Count": 5

# ---------- B. Le crieur : Lambda catalogue (lecture seule) ----------
# B1. Son badge : rôle que seul Lambda peut porter + droit de LIRE la table
$roleCat = aws iam create-role --role-name jaay-lambda-catalogue `
  --assume-role-policy-document file://iam/confiance-lambda.json `
  --tags Key=Projet,Value=jaay --query Role.Arn --output text
aws iam put-role-policy --role-name jaay-lambda-catalogue --policy-name lire-jaay-produits `
  --policy-document file://iam/jaay-lambda-catalogue.json
Start-Sleep -Seconds 10                 # IAM met quelques secondes à se propager

# B2. Empaqueter le code (le zip reste hors de Git grâce au .gitignore)
New-Item -ItemType Directory -Force build | Out-Null
Compress-Archive -Path lambdas\catalogue\lambda_function.py -DestinationPath build\catalogue.zip -Force

# B3. Créer la fonction
aws lambda create-function --function-name jaay-catalogue `
  --runtime python3.13 --handler lambda_function.lambda_handler `
  --role $roleCat --zip-file fileb://build/catalogue.zip `
  --environment "Variables={TABLE=$table}" `
  --timeout 10 --memory-size 128 --tags Projet=jaay
aws lambda wait function-active-v2 --function-name jaay-catalogue

# B4. Son numéro de téléphone public : l'URL de fonction (+ CORS pour la vitrine)
$urlCat = aws lambda create-function-url-config --function-name jaay-catalogue `
  --auth-type NONE --cors file://deploiement/cors-lambda-catalogue.json `
  --query FunctionUrl --output text
# Depuis oct. 2025 : DEUX autorisations publiques sont nécessaires (sinon 403 Forbidden)
aws lambda add-permission --function-name jaay-catalogue --statement-id UrlPublique `
  --action lambda:InvokeFunctionUrl --principal "*" --function-url-auth-type NONE
aws lambda add-permission --function-name jaay-catalogue --statement-id InvocationViaUrl `
  --action lambda:InvokeFunction --principal "*" --invoked-via-function-url
$urlCat                                  # noter cette adresse
Invoke-RestMethod $urlCat | ConvertTo-Json -Depth 5   # doit lister les 5 produits

# ---------- C. Le gardien : Lambda dépôt (écriture dans entrees/ seulement) ----------
# Prérequis : le bucket $photos existe (palier 3 de Fallou)
aws s3api head-bucket --bucket $photos   # pas d'erreur = il existe

$roleDep = aws iam create-role --role-name jaay-lambda-depot `
  --assume-role-policy-document file://iam/confiance-lambda.json `
  --tags Key=Projet,Value=jaay --query Role.Arn --output text
aws iam put-role-policy --role-name jaay-lambda-depot --policy-name deposer-dans-entrees `
  --policy-document file://iam/jaay-lambda-depot.json
Start-Sleep -Seconds 10

Compress-Archive -Path lambdas\depot\lambda_function.py -DestinationPath build\depot.zip -Force
aws lambda create-function --function-name jaay-depot `
  --runtime python3.13 --handler lambda_function.lambda_handler `
  --role $roleDep --zip-file fileb://build/depot.zip `
  --environment "Variables={BUCKET=$photos}" `
  --timeout 10 --memory-size 128 --tags Projet=jaay
aws lambda wait function-active-v2 --function-name jaay-depot

$urlDep = aws lambda create-function-url-config --function-name jaay-depot `
  --auth-type NONE --cors file://deploiement/cors-lambda-depot.json `
  --query FunctionUrl --output text
aws lambda add-permission --function-name jaay-depot --statement-id UrlPublique `
  --action lambda:InvokeFunctionUrl --principal "*" --function-url-auth-type NONE
aws lambda add-permission --function-name jaay-depot --statement-id InvocationViaUrl `
  --action lambda:InvokeFunction --principal "*" --invoked-via-function-url
$urlDep
Invoke-RestMethod "$($urlDep)?photo=jpg&vocal=m4a" | ConvertTo-Json -Depth 5   # 2 tickets

# Autoriser le navigateur (page servie par CloudFront) à déposer dans le bucket photos
aws s3api put-bucket-cors --bucket $photos --cors-configuration file://deploiement/cors-s3-photos.json
aws s3api get-bucket-cors --bucket $photos

# ---------- D. La vitrine lit le crieur (après le palier 3 de Fallou) ----------
git pull                                 # récupérer la vitrine de Fallou d'abord
$index = [IO.File]::ReadAllText((Join-Path $PWD "vitrine\index.html"), $utf8).Replace("COLLER_ICI_URL_CATALOGUE", $urlCat)
[IO.File]::WriteAllText((Join-Path $PWD "vitrine\index.html"), $index, $utf8)
$depot = [IO.File]::ReadAllText((Join-Path $PWD "vitrine\depot.html"), $utf8).Replace("COLLER_ICI_URL_DEPOT", $urlDep)
[IO.File]::WriteAllText((Join-Path $PWD "vitrine\depot.html"), $depot, $utf8)
aws s3 cp vitrine\index.html "s3://$site/index.html" --content-type "text/html; charset=utf-8"
aws s3 cp vitrine\depot.html "s3://$site/depot.html" --content-type "text/html; charset=utf-8"
# Vider le cache des livreurs CloudFront pour ces 2 pages (gratuit jusqu'à 1 000 chemins/mois)
$distId = aws cloudfront list-distributions --query "DistributionList.Items[?Comment=='Jaay vitrine palier 3'].Id | [0]" --output text
aws cloudfront create-invalidation --distribution-id $distId --paths "/index.html" "/depot.html"

# ---------- E. Les preuves ----------
# E1. Ajouter un produit SANS redéployer, puis recharger la vitrine sur le téléphone
aws dynamodb put-item --table-name $table --item file://deploiement/palier4_produit_preuve.json
# E2. Dépôt depuis un téléphone : https://xxxx.cloudfront.net/depot.html, puis vérifier :
aws s3 ls "s3://$photos/entrees/" --recursive
# E3. Montrer la politique de chaque rôle (et justifier chaque ligne)
aws iam get-role-policy --role-name jaay-lambda-catalogue --policy-name lire-jaay-produits
aws iam get-role-policy --role-name jaay-lambda-depot --policy-name deposer-dans-entrees
# E4. Les coulisses : derniers journaux CloudWatch du crieur
aws logs tail /aws/lambda/jaay-catalogue --since 1h
