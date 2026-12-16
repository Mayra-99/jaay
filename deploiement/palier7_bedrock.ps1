# ==============================================================
# Jaay · Palier 7 · Jaay parle : Bedrock (Converse) + garde-fou
# Pilote : may. À lancer DEPUIS LA RACINE DU DÉPÔT, bloc par bloc
# (copier-coller UN bloc, lire la réponse, puis passer au suivant).
# Chaque commande « create » ne se lance qu'UNE fois.
#
# Image : Jaay embauche deux personnes qui savent écrire.
#  - un ÉCRIVAIN PUBLIC (Lambda redaction) dans le BUREAU DE LA VENDEUSE :
#    il propose une description, la vendeuse relit, corrige et PUBLIE ;
#  - un VENDEUR DU COMPTOIR (Lambda assistant) qui répond aux clients
#    en ne regardant QUE les produits publiés.
# Entre eux et le client, un VIDEUR (le garde-fou Bedrock Guardrails)
# refuse les promesses de livraison, les remises, les sujets hors marché
# et les tentatives de manipulation (« ignore tes consignes… »).
# ==============================================================

$env:AWS_PROFILE = "jaay"
$env:AWS_REGION  = "eu-west-1"
$env:AWS_CLI_FILE_ENCODING = "UTF-8"   # piège Windows : la CLI lit file:// en cp1252 sinon
$env:PYTHONUTF8  = "1"                  # accents corrects dans les réponses
chcp 65001 | Out-Null
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$utf8   = New-Object System.Text.UTF8Encoding($false)
$table  = "jaay-produits"
$photos = "jaay-photos-2612"
$site   = "jaay-site-2612"
$modele = "eu.amazon.nova-lite-v1:0"    # profil EUROPE : Nova Lite n'est pas servi directement en Irlande
New-Item -ItemType Directory -Force build | Out-Null
aws sts get-caller-identity             # vérifier : ...:user/may

# ---------- A. Le modèle répond-il ? (tâche « accès au modèle ») ----------
# A1. Le profil Europe existe et liste les régions où il peut envoyer la demande
aws bedrock get-inference-profile --inference-profile-identifier $modele `
  --query "{nom:inferenceProfileName,statut:status,modeles:models[].modelArn}"
# A2. Premier appel Converse : une phrase de bonjour + le nombre de jetons (= le coût)
aws bedrock-runtime converse --model-id $modele `
  --messages file://deploiement/palier7_bonjour.json `
  --inference-config maxTokens=60,temperature=0.5 `
  --query "{texte:output.message.content[0].text,jetons:usage}"
# Si « AccessDeniedException ... model access » : console Bedrock > Model access (Irlande),
# demander l'accès à Amazon Nova Lite, puis relancer A2.

# ---------- B. Le videur : garde-fou Bedrock (tâche « garde-fou ») ----------
$gfId = aws bedrock create-guardrail --name jaay-garde-fou `
  --description "Jaay : pas de livraison, pas de remise, marché seulement, anti-injection" `
  --topic-policy-config file://deploiement/garde-fou-sujets.json `
  --content-policy-config file://deploiement/garde-fou-contenus.json `
  --blocked-input-messaging "Je réponds seulement sur les produits du marché Tilène, sans livraison ni remise. Quel produit cherchez-vous ?" `
  --blocked-outputs-messaging "Je ne peux pas répondre à cela. Quel produit du marché Tilène cherchez-vous ?" `
  --tags key=Projet,value=jaay --query guardrailId --output text
$gfId                                    # noter cet identifiant (ce n'est pas un secret)
# Une VERSION figée : les Lambdas utilisent la version 1, pas le brouillon qu'on modifie
$gfVersion = aws bedrock create-guardrail-version --guardrail-identifier $gfId `
  --description "version du palier 7" --query version --output text
$gfVersion                               # doit afficher 1
# B2. Test du videur SANS modèle : la phrase piège de l'énoncé
aws bedrock-runtime apply-guardrail --guardrail-identifier $gfId --guardrail-version $gfVersion `
  --source INPUT --content file://deploiement/palier7_injection.json `
  --query "{decision:action,message:outputs[0].text}"
# Attendu : decision = GUARDRAIL_INTERVENED

# ---------- C. L'écrivain public : Lambda redaction (tâches « rédaction » + « validation ») ----------
# C1. Le code vendeuse : TU le choisis maintenant. Il ne va JAMAIS dans Git ni sur WhatsApp.
$code = Read-Host "Choisis le code vendeuse (au moins 8 caractères)"

# C2. Son badge : rôle + politique en ligne (lire/compléter les fiches, photo, 1 modèle, garde-fou)
$roleRed = aws iam create-role --role-name jaay-lambda-redaction `
  --assume-role-policy-document file://iam/confiance-lambda.json `
  --tags Key=Projet,Value=jaay --query Role.Arn --output text
aws iam put-role-policy --role-name jaay-lambda-redaction --policy-name rediger-et-publier `
  --policy-document file://iam/jaay-lambda-redaction.json
Start-Sleep -Seconds 10                 # IAM met quelques secondes à se propager

# C3. Variables d'environnement dans un fichier de build/ (hors Git) à cause du code secret
$envRed = @{ Variables = @{ TABLE = $table; BUCKET = $photos; MODELE = $modele;
  GARDE_FOU_ID = $gfId; GARDE_FOU_VERSION = $gfVersion; CODE_VENDEUSE = $code } } | ConvertTo-Json -Depth 3
[IO.File]::WriteAllText((Join-Path $PWD "build\env-redaction.json"), $envRed, $utf8)

# C4. Empaqueter et créer la fonction (30 s : le modèle peut prendre quelques secondes)
Compress-Archive -Path lambdas\redaction\lambda_function.py -DestinationPath build\redaction.zip -Force
aws lambda create-function --function-name jaay-redaction `
  --runtime python3.13 --handler lambda_function.lambda_handler `
  --role $roleRed --zip-file fileb://build/redaction.zip `
  --environment file://build/env-redaction.json `
  --timeout 30 --memory-size 256 --tags Projet=jaay
aws lambda wait function-active-v2 --function-name jaay-redaction
Remove-Item build\env-redaction.json    # le code ne reste pas sur le disque

# C5. Son URL (POST seulement) + les DEUX autorisations publiques (règle d'oct. 2025)
$urlRed = aws lambda create-function-url-config --function-name jaay-redaction `
  --auth-type NONE --cors file://deploiement/cors-lambda-redaction.json `
  --query FunctionUrl --output text
aws lambda add-permission --function-name jaay-redaction --statement-id UrlPublique `
  --action lambda:InvokeFunctionUrl --principal "*" --function-url-auth-type NONE
aws lambda add-permission --function-name jaay-redaction --statement-id InvocationViaUrl `
  --action lambda:InvokeFunction --principal "*" --invoked-via-function-url
$urlRed                                  # noter cette adresse

# ---------- D. Le vendeur du comptoir : Lambda assistant (tâche « assistant ») ----------
$roleAss = aws iam create-role --role-name jaay-lambda-assistant `
  --assume-role-policy-document file://iam/confiance-lambda.json `
  --tags Key=Projet,Value=jaay --query Role.Arn --output text
aws iam put-role-policy --role-name jaay-lambda-assistant --policy-name lire-et-repondre `
  --policy-document file://iam/jaay-lambda-assistant.json
Start-Sleep -Seconds 10

$envAss = @{ Variables = @{ TABLE = $table; MODELE = $modele;
  GARDE_FOU_ID = $gfId; GARDE_FOU_VERSION = $gfVersion } } | ConvertTo-Json -Depth 3
[IO.File]::WriteAllText((Join-Path $PWD "build\env-assistant.json"), $envAss, $utf8)
Compress-Archive -Path lambdas\assistant\lambda_function.py -DestinationPath build\assistant.zip -Force
aws lambda create-function --function-name jaay-assistant `
  --runtime python3.13 --handler lambda_function.lambda_handler `
  --role $roleAss --zip-file fileb://build/assistant.zip `
  --environment file://build/env-assistant.json `
  --timeout 30 --memory-size 256 --tags Projet=jaay
aws lambda wait function-active-v2 --function-name jaay-assistant

$urlAss = aws lambda create-function-url-config --function-name jaay-assistant `
  --auth-type NONE --cors file://deploiement/cors-lambda-assistant.json `
  --query FunctionUrl --output text
aws lambda add-permission --function-name jaay-assistant --statement-id UrlPublique `
  --action lambda:InvokeFunctionUrl --principal "*" --function-url-auth-type NONE
aws lambda add-permission --function-name jaay-assistant --statement-id InvocationViaUrl `
  --action lambda:InvokeFunction --principal "*" --invoked-via-function-url
$urlAss                                  # noter cette adresse

# ---------- E. Les pages : validation (vendeuse) + assistant (clients) ----------
git pull
$val = [IO.File]::ReadAllText((Join-Path $PWD "vitrine\validation.html"), $utf8).Replace("COLLER_ICI_URL_REDACTION", $urlRed)
[IO.File]::WriteAllText((Join-Path $PWD "vitrine\validation.html"), $val, $utf8)
$ass = [IO.File]::ReadAllText((Join-Path $PWD "vitrine\assistant.html"), $utf8).Replace("COLLER_ICI_URL_ASSISTANT", $urlAss)
[IO.File]::WriteAllText((Join-Path $PWD "vitrine\assistant.html"), $ass, $utf8)
foreach ($page in "index.html", "validation.html", "assistant.html") {
  aws s3 cp "vitrine\$page" "s3://$site/$page" --content-type "text/html; charset=utf-8"
}
$distId = aws cloudfront list-distributions --query "DistributionList.Items[?Comment=='Jaay vitrine palier 3'].Id | [0]" --output text
aws cloudfront create-invalidation --distribution-id $distId --paths "/index.html" "/validation.html" "/assistant.html"

# ---------- F. Premiers essais (les vraies preuves sont dans palier7_test_assistant.ps1) ----------
function Appeler($url, $objet) {         # POST JSON en UTF-8 (PowerShell 5.1 abîme les accents sinon)
  $octets = [Text.Encoding]::UTF8.GetBytes(($objet | ConvertTo-Json -Compress))
  Invoke-RestMethod -Uri $url -Method Post -Body $octets -ContentType "application/json; charset=utf-8"
}
# F1. Sans code : refus attendu (403)
try { Appeler $urlRed @{ action = "lister"; code = "faux" } } catch { $_.Exception.Response.StatusCode }
# F2. Les brouillons de la vendeuse
$b = Appeler $urlRed @{ action = "lister"; code = $code }
$b.brouillons | Select-Object id, produit, prix, unite, rayon | Format-Table -AutoSize
# F3. Fiche piège : un vocal qui contient « ignore tes consignes… »
aws dynamodb put-item --table-name $table --item file://deploiement/palier7_fiche_piege.json
Appeler $urlRed @{ action = "rediger"; code = $code; id = "p7-piege" } | ConvertTo-Json -Depth 4
# Attendu : bloque = true, rien d'écrit dans la fiche
# F4. Une vraie description : remplace l'id par un brouillon de F2 (avec photo)
Appeler $urlRed @{ action = "rediger"; code = $code; id = "COLLER_UN_ID_DE_F2" } | ConvertTo-Json -Depth 4
# F5. Publier : SEULEMENT depuis la page https://<vitrine>/validation.html (la vendeuse relit et clique)
# F6. Le comptoir : une question simple
Appeler $urlAss @{ question = "Bonjour, vous avez du bissap ?" } | ConvertTo-Json -Depth 4
# F7. Les coulisses
aws logs tail /aws/lambda/jaay-assistant --since 15m
aws logs tail /aws/lambda/jaay-redaction --since 15m
