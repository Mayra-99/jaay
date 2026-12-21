# ==============================================================
# Jaay · Nettoyage final : supprimer TOUTES les ressources AWS du projet
# Responsable : Fallou (rôle permanent « sécurité et nettoyage »).
#
# ⚠ À lancer SEULEMENT APRÈS LA DÉMO DU 18 DÉCEMBRE : après ce script,
#   la vitrine, les pages et les Lambdas n'existent plus.
#
# Image : on rend le stand du marché. On décroche l'enseigne (CloudFront),
# on vide et on rend les entrepôts (S3), on brûle le cahier (DynamoDB),
# on renvoie les employés (Lambdas), on rend leurs badges (rôles IAM),
# on renvoie le videur (garde-fou) et le carnet de mots (Transcribe).
#
# Usage, depuis la RACINE du dépôt, dans PowerShell :
#   aws login --profile jaay
#   .\nettoyage\nettoyer.ps1                 # tout supprimer (demande confirmation)
#   .\nettoyage\nettoyer.ps1 -Verifier       # seulement lister ce qui reste
# Chaque étape continue même si une ressource est déjà supprimée.
# ==============================================================
param([switch]$Verifier)

$env:AWS_PROFILE = "jaay"
$env:AWS_REGION  = "eu-west-1"
$env:PYTHONUTF8  = "1"
chcp 65001 | Out-Null
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$ErrorActionPreference = "Continue"
$utf8 = New-Object System.Text.UTF8Encoding($false)
New-Item -ItemType Directory -Force build | Out-Null

# ---------- Ce que le projet a créé (noms fixés dans les scripts des paliers) ----------
$lambdas  = "jaay-catalogue", "jaay-depot", "jaay-vision", "jaay-ecoute", "jaay-redaction", "jaay-assistant", "jaay-question"
$roles    = "jaay-lambda-catalogue", "jaay-lambda-depot", "jaay-lambda-vision", "jaay-lambda-ecoute",
            "jaay-lambda-redaction", "jaay-lambda-assistant", "jaay-lambda-question", "jaay-ec2-ssm"
$buckets  = "jaay-photos-2612", "jaay-site-2612"
$table    = "jaay-produits"
$vocab    = "jaay-marche-fr"
$gardeFou = "jaay-garde-fou"
$commentaireCF = "Jaay vitrine palier 3"

function Titre($t) { Write-Host "`n==== $t ====" -ForegroundColor Cyan }

function Etat {
  Titre "Ce qui reste dans le compte (région eu-west-1)"
  Write-Host "Lambdas   :" (aws lambda list-functions --query "Functions[?starts_with(FunctionName,'jaay-')].FunctionName" --output text)
  Write-Host "Rôles     :" (aws iam list-roles --query "Roles[?starts_with(RoleName,'jaay-')].RoleName" --output text)
  Write-Host "Buckets   :" (aws s3api list-buckets --query "Buckets[?starts_with(Name,'jaay-')].Name" --output text)
  Write-Host "Tables    :" (aws dynamodb list-tables --query "TableNames[?starts_with(@,'jaay-')]" --output text)
  Write-Host "CloudFront:" (aws cloudfront list-distributions --query "DistributionList.Items[?Comment=='$commentaireCF'].[Id,Status,Enabled]" --output text)
  Write-Host "OAC       :" (aws cloudfront list-origin-access-controls --query "OriginAccessControlList.Items[?Name=='jaay-oac'].Id" --output text)
  Write-Host "Garde-fou :" (aws bedrock list-guardrails --query "guardrails[?name=='$gardeFou'].id" --output text)
  Write-Host "Vocabulaire:" (aws transcribe list-vocabularies --name-contains jaay --query "Vocabularies[].VocabularyName" --output text)
  Write-Host "Journaux  :" (aws logs describe-log-groups --log-group-name-prefix /aws/lambda/jaay- --query "logGroups[].logGroupName" --output text)
  Write-Host "EC2 actives:" (aws ec2 describe-instances --filters "Name=tag:Projet,Values=jaay" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query "Reservations[].Instances[].InstanceId" --output text)
  Write-Host "Volumes EBS:" (aws ec2 describe-volumes --filters "Name=tag:Projet,Values=jaay" --query "Volumes[].VolumeId" --output text)
  Write-Host "(Une ligne vide après les deux-points = plus rien à payer pour ce service.)"
}

if ($Verifier) { Etat; return }

aws sts get-caller-identity --query Arn --output text
$ok = Read-Host "Tout Jaay va être SUPPRIMÉ (vitrine comprise). Tape SUPPRIMER pour continuer"
if ($ok -ne "SUPPRIMER") { Write-Host "Annulé, rien n'a été supprimé."; return }

# ---------- 1. CloudFront : désactiver d'abord (le plus long, 5 à 15 min) ----------
Titre "1. CloudFront : désactivation de la distribution"
$distId = aws cloudfront list-distributions --query "DistributionList.Items[?Comment=='$commentaireCF'].Id | [0]" --output text
if ($distId -and $distId -ne "None") {
  $etag = aws cloudfront get-distribution-config --id $distId --query ETag --output text
  $cfg = aws cloudfront get-distribution-config --id $distId --query DistributionConfig --output json
  [IO.File]::WriteAllText((Join-Path $PWD "build\cf-config.json"), ($cfg | Out-String), $utf8)
  # On passe "Enabled" à false avec Python (évite les pièges de ConvertTo-Json de PowerShell 5.1)
  python -c "import json; p='build/cf-config.json'; d=json.load(open(p)); d['Enabled']=False; json.dump(d,open(p,'w'))"
  aws cloudfront update-distribution --id $distId --if-match $etag `
    --distribution-config file://build/cf-config.json --query "Distribution.Status" --output text
} else { Write-Host "Aucune distribution Jaay : rien à faire." }

# ---------- 2. Les Lambdas, leurs URLs et leurs journaux ----------
Titre "2. Lambdas, URLs et journaux CloudWatch"
foreach ($f in $lambdas) {
  aws lambda delete-function-url-config --function-name $f 2>$null | Out-Null
  aws lambda delete-function --function-name $f 2>$null | Out-Null
  if ($LASTEXITCODE -eq 0) { Write-Host "supprimée : $f" } else { Write-Host "déjà absente : $f" }
  aws logs delete-log-group --log-group-name "/aws/lambda/$f" 2>$null
}

# ---------- 3. Les buckets S3 (versionnés : il faut vider TOUTES les versions) ----------
Titre "3. Buckets S3"
function Vider-Bucket($b) {
  aws s3api put-bucket-notification-configuration --bucket $b --notification-configuration "{}" 2>$null
  foreach ($sorte in "Versions", "DeleteMarkers") {
    do {
      # 1 000 objets maximum par appel de suppression
      $json = aws s3api list-object-versions --bucket $b --max-items 1000 `
        --query "{Objects: $sorte[].{Key: Key, VersionId: VersionId}, Quiet: ``true``}" --output json
      $lot = $json | Out-String | ConvertFrom-Json
      $n = @($lot.Objects).Count
      if ($lot.Objects -and $n -gt 0) {
        [IO.File]::WriteAllText((Join-Path $PWD "build\a-supprimer.json"), ($json | Out-String), $utf8)
        aws s3api delete-objects --bucket $b --delete file://build/a-supprimer.json --query "length(Errors || ``[]``)" --output text | Out-Null
        Write-Host "  $b : $n $sorte supprimés"
      }
    } while ($lot.Objects -and $n -gt 0)
  }
}
foreach ($b in $buckets) {
  aws s3api head-bucket --bucket $b 2>$null | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Host "déjà absent : $b"; continue }
  Vider-Bucket $b
  aws s3api delete-bucket --bucket $b
  if ($LASTEXITCODE -eq 0) { Write-Host "supprimé : $b" }
}

# ---------- 4. Le cahier DynamoDB ----------
Titre "4. Table DynamoDB"
foreach ($t in @($table, "jaay-vendeuses")) {          # les fiches, puis les vendeuses et leurs empreintes de code
  aws dynamodb delete-table --table-name $t --query "TableDescription.TableStatus" --output text 2>$null
  if ($LASTEXITCODE -ne 0) { Write-Host "déjà absente : $t" }
}

# ---------- 5. Bedrock (garde-fou) et Transcribe (vocabulaire + tâches) ----------
Titre "5. Garde-fou Bedrock, vocabulaire et tâches Transcribe"
$gfId = aws bedrock list-guardrails --query "guardrails[?name=='$gardeFou'].id | [0]" --output text
if ($gfId -and $gfId -ne "None") { aws bedrock delete-guardrail --guardrail-identifier $gfId; Write-Host "supprimé : garde-fou $gfId" }
else { Write-Host "déjà absent : garde-fou" }
aws transcribe delete-vocabulary --vocabulary-name $vocab 2>$null
if ($LASTEXITCODE -eq 0) { Write-Host "supprimé : vocabulaire $vocab" } else { Write-Host "déjà absent : vocabulaire" }
$taches = aws transcribe list-transcription-jobs --job-name-contains jaay --max-results 100 `
  --query "TranscriptionJobSummaries[].TranscriptionJobName" --output text
foreach ($t in ($taches -split "\s+" | Where-Object { $_ })) { aws transcribe delete-transcription-job --transcription-job-name $t }
Write-Host "tâches Transcribe supprimées : $(@($taches -split '\s+' | Where-Object { $_ }).Count) (relancer le script s'il en reste plus de 100)"

# ---------- 6. Les badges : rôles IAM (politiques en ligne, politiques attachées, profil EC2) ----------
Titre "6. Rôles IAM"
foreach ($r in $roles) {
  aws iam get-role --role-name $r --query Role.RoleName --output text 2>$null | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Host "déjà absent : $r"; continue }
  foreach ($p in ((aws iam list-role-policies --role-name $r --query PolicyNames --output text) -split "\s+" | Where-Object { $_ })) {
    aws iam delete-role-policy --role-name $r --policy-name $p
  }
  foreach ($a in ((aws iam list-attached-role-policies --role-name $r --query "AttachedPolicies[].PolicyArn" --output text) -split "\s+" | Where-Object { $_ })) {
    aws iam detach-role-policy --role-name $r --policy-arn $a
  }
  foreach ($ip in ((aws iam list-instance-profiles-for-role --role-name $r --query "InstanceProfiles[].InstanceProfileName" --output text) -split "\s+" | Where-Object { $_ })) {
    aws iam remove-role-from-instance-profile --instance-profile-name $ip --role-name $r
    aws iam delete-instance-profile --instance-profile-name $ip
  }
  aws iam delete-role --role-name $r
  if ($LASTEXITCODE -eq 0) { Write-Host "supprimé : $r" }
}

# ---------- 7. CloudFront : supprimer une fois la désactivation terminée, puis la clé OAC ----------
Titre "7. CloudFront : attente de la désactivation puis suppression"
if ($distId -and $distId -ne "None") {
  Write-Host "Attente que CloudFront ait fini de se désactiver (5 à 15 minutes, ne ferme pas la fenêtre)…"
  aws cloudfront wait distribution-deployed --id $distId
  $etag = aws cloudfront get-distribution --id $distId --query ETag --output text
  aws cloudfront delete-distribution --id $distId --if-match $etag
  if ($LASTEXITCODE -eq 0) { Write-Host "supprimée : distribution $distId" }
  else { Write-Host "Pas encore possible : relance plus tard  .\nettoyage\nettoyer.ps1  (les étapes déjà faites seront sautées)" }
}
$oacId = aws cloudfront list-origin-access-controls --query "OriginAccessControlList.Items[?Name=='jaay-oac'].Id | [0]" --output text
if ($oacId -and $oacId -ne "None") {
  $etag = aws cloudfront get-origin-access-control --id $oacId --query ETag --output text
  aws cloudfront delete-origin-access-control --id $oacId --if-match $etag
  if ($LASTEXITCODE -eq 0) { Write-Host "supprimée : clé OAC $oacId" }
}

# ---------- 8. Vérification finale (capture pour docs/preuves/fin_nettoyage.png) ----------
Remove-Item build\cf-config.json, build\a-supprimer.json -ErrorAction SilentlyContinue
Etat

# ---------- Ce qu'on GARDE volontairement (à supprimer à la main APRÈS la facture finale) ----------
# - Les utilisateurs IAM (may, fallou, atou, stagiaire), le groupe jaay-dev et leurs MFA :
#   on en a besoin pour se connecter et vérifier la facture.
# - Le budget jaay-budget : il continue de surveiller les 10 $ (gratuit).
# Quand la facture du mois est vérifiée (capture Billing), may (titulaire du compte) décide
# de supprimer ces utilisateurs ou de fermer le compte.
