# ==============================================================
# Jaay · Assistant · Question à voix haute (Lambda jaay-question)
# À lancer BLOC PAR BLOC depuis la racine du dépôt (PowerShell),
# après : aws login --profile jaay
# ==============================================================
$env:AWS_PROFILE = "jaay"
$env:AWS_DEFAULT_REGION = "eu-west-1"
$utf8 = New-Object System.Text.UTF8Encoding $false     # UTF-8 sans BOM (accents corrects)
New-Item -ItemType Directory -Force build | Out-Null

# ---------- A. Le rôle : questions/ seulement + Transcribe + son journal ----------
$role = aws iam create-role --role-name jaay-lambda-question `
  --assume-role-policy-document file://iam/confiance-lambda.json `
  --tags Key=Projet,Value=jaay --query Role.Arn --output text
aws iam put-role-policy --role-name jaay-lambda-question --policy-name ecrire-la-question `
  --policy-document file://iam/jaay-lambda-question.json
$role
Start-Sleep -Seconds 10                                  # le temps que le rôle soit connu partout

# ---------- B. La Lambda ----------
$config = @{ Variables = @{ BUCKET = "jaay-photos-2612"; VOCABULAIRE = "jaay-marche-fr" } } | ConvertTo-Json -Depth 3
[IO.File]::WriteAllText((Join-Path $PWD "build\env-question.json"), $config, $utf8)
Compress-Archive -Path lambdas\question\lambda_function.py -DestinationPath build\question.zip -Force
aws lambda create-function --function-name jaay-question `
  --runtime python3.13 --handler lambda_function.lambda_handler `
  --role $role --zip-file fileb://build/question.zip `
  --environment file://build/env-question.json `
  --timeout 60 --memory-size 256 --tags Projet=jaay --query State
aws lambda wait function-active-v2 --function-name jaay-question

# ---------- C. Son adresse publique (URL de fonction) ----------
$urlQ = aws lambda create-function-url-config --function-name jaay-question `
  --auth-type NONE --cors file://deploiement/cors-lambda-question.json `
  --query FunctionUrl --output text
aws lambda add-permission --function-name jaay-question --statement-id UrlPublique `
  --action lambda:InvokeFunctionUrl --principal "*" --function-url-auth-type NONE --query Statement
aws lambda add-permission --function-name jaay-question --statement-id InvocationViaUrl `
  --action lambda:InvokeFunction --principal "*" --invoked-via-function-url --query Statement
$urlQ                                                    # noter cette adresse

# ---------- D. Premier essai avec un vocal de test (sans navigateur) ----------
$son = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $PWD "donnees_test\vocaux\vocal_01.m4a")))
$corps = @{ audio = $son; format = "m4a" } | ConvertTo-Json
$rep = Invoke-WebRequest -Uri $urlQ -Method Post -ContentType "application/json; charset=utf-8" `
  -Body ([Text.Encoding]::UTF8.GetBytes($corps)) -UseBasicParsing
[Text.Encoding]::UTF8.GetString($rep.RawContentStream.ToArray())   # attendu : {"texte": "...", "attente_s": ...}

# ---------- E. La page : coller l'adresse, téléverser, invalider ----------
$page = [IO.File]::ReadAllText((Join-Path $PWD "vitrine\assistant.html"), $utf8).Replace("COLLER_ICI_URL_QUESTION", $urlQ)
[IO.File]::WriteAllText((Join-Path $PWD "vitrine\assistant.html"), $page, $utf8)
Select-String -Path vitrine\assistant.html -Pattern "URL_QUESTION ="   # doit montrer l'adresse lambda-url
aws s3 cp vitrine\assistant.html s3://jaay-site-2612/assistant.html --content-type "text/html; charset=utf-8"
aws s3 cp vitrine\jaay.css s3://jaay-site-2612/jaay.css --content-type "text/css; charset=utf-8"
aws cloudfront create-invalidation --distribution-id E11ZMJCJA4GY41 --paths "/assistant.html" "/jaay.css" --query Invalidation.Status
