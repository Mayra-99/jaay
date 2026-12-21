# ==============================================================
# Jaay · Les vendeuses et leurs codes (table jaay-vendeuses)
# Image : au marché, chaque vendeuse a la clé de SON étal.
# La table garde le NOM et l'EMPREINTE du code (SHA-256), jamais le code :
# même en lisant la table, on ne retrouve pas le code d'une vendeuse.
#
# Mode d'emploi (PowerShell, à la racine du dépôt, après aws login --profile jaay) :
#   . .\deploiement\vendeuses.ps1          # charge les 4 commandes (le point + espace au début)
#   Creer-TableVendeuses                    # une seule fois
#   Ajouter-Vendeuse -Nom "Awa"             # le code est demandé en caché, 2 fois
#   Lister-Vendeuses
#   Retirer-Vendeuse -Nom "Awa"             # son code ne marche plus (ses fiches restent)
#
# Le nom doit être écrit comme dans les fiches existantes (Awa, Fatou, Khady...) :
# c'est lui qui relie une vendeuse à ses fiches.
# Les codes ne vont JAMAIS dans Git, WhatsApp ou une capture : on les donne de vive voix.
# ==============================================================
$env:AWS_PROFILE = "jaay"
$env:AWS_DEFAULT_REGION = "eu-west-1"
$env:AWS_CLI_FILE_ENCODING = "UTF-8"      # pour les noms avec accents (sinon la CLI lit en cp1252)
$TableVendeuses = "jaay-vendeuses"

function Empreinte([string]$texte) {
  # Même calcul que la Lambda rédaction : SHA-256 du code (espaces autour retirés), en hexadécimal minuscule
  $octets = [Text.Encoding]::UTF8.GetBytes($texte.Trim())
  $sha = [Security.Cryptography.SHA256]::Create()
  ($sha.ComputeHash($octets) | ForEach-Object { $_.ToString("x2") }) -join ""
}

function Ecrire-SansBOM([string]$chemin, [string]$contenu) {
  # Windows PowerShell 5.1 ajoute un BOM avec Out-File : la CLI AWS n'en veut pas
  [IO.File]::WriteAllText($chemin, $contenu, (New-Object Text.UTF8Encoding($false)))
}

function Json-EnFichier($objet, [string]$nom) {
  # Les guillemets d'un JSON passé directement à aws.exe sont mangés par PowerShell 5.1 :
  # on passe donc TOUJOURS le JSON par un petit fichier (file://...)
  $chemin = Join-Path $env:TEMP "$nom.json"
  Ecrire-SansBOM $chemin ($objet | ConvertTo-Json -Compress -Depth 5)
  return "file://$chemin"
}

function Creer-TableVendeuses {
  aws dynamodb create-table --table-name $TableVendeuses `
    --attribute-definitions AttributeName=empreinte,AttributeType=S `
    --key-schema AttributeName=empreinte,KeyType=HASH `
    --billing-mode PAY_PER_REQUEST `
    --tags Key=Projet,Value=jaay `
    --query "TableDescription.TableStatus" --output text
  aws dynamodb wait table-exists --table-name $TableVendeuses
  Write-Host "Table $TableVendeuses prête."
}

function Lister-Vendeuses {
  # On n'affiche que les noms et les dates : les empreintes ne servent à rien à l'écran
  aws dynamodb scan --table-name $TableVendeuses `
    --projection-expression "nom, cree_le" `
    --query "Items[].[nom.S, cree_le.S]" --output table
}

function Ajouter-Vendeuse([Parameter(Mandatory = $true)][string]$Nom) {
  $Nom = $Nom.Trim()
  if ($Nom.Length -lt 2 -or $Nom.Length -gt 40) { Write-Host "Le nom doit faire entre 2 et 40 caractères." -ForegroundColor Red; return }

  # 1. Le nom ne doit pas déjà exister (sinon deux vendeuses partageraient les mêmes fiches)
  $existe = aws dynamodb scan --table-name $TableVendeuses `
    --filter-expression "nom = :n" `
    --expression-attribute-values (Json-EnFichier @{ ":n" = @{ S = $Nom } } "jaay-nom") `
    --query "Count" --output text
  if ($existe -ne "0") { Write-Host "Une vendeuse « $Nom » existe déjà." -ForegroundColor Red; return }

  # 2. Le code, tapé en caché, deux fois (Read-Host seul sur sa ligne : ne pas le coller avec d'autres lignes)
  $s1 = Read-Host "Code de $Nom (8 caractères ou plus, lettres et chiffres)" -AsSecureString
  $s2 = Read-Host "Retapez le code" -AsSecureString
  $c1 = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s1))
  $c2 = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s2))
  if ($c1 -ne $c2) { Write-Host "Les deux codes sont différents." -ForegroundColor Red; return }
  if ($c1.Trim().Length -lt 8) { Write-Host "Code trop court : 8 caractères minimum." -ForegroundColor Red; return }

  # 3. On range le nom + l'empreinte (le code lui-même n'est écrit nulle part)
  $item = Json-EnFichier @{
    empreinte = @{ S = (Empreinte $c1) }
    nom       = @{ S = $Nom }
    cree_le   = @{ S = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ") }
  } "jaay-vendeuse"
  aws dynamodb put-item --table-name $TableVendeuses --item $item `
    --condition-expression "attribute_not_exists(empreinte)"
  $ok = $LASTEXITCODE
  Remove-Item (Join-Path $env:TEMP "jaay-vendeuse.json")
  $c1 = $null; $c2 = $null
  if ($ok -eq 0) { Write-Host "Vendeuse « $Nom » ajoutée. Donnez-lui son code de vive voix." -ForegroundColor Green }
  else { Write-Host "Refusé : ce code est peut-être déjà pris par une autre vendeuse. Choisissez-en un autre." -ForegroundColor Red }
}

function Retirer-Vendeuse([Parameter(Mandatory = $true)][string]$Nom) {
  # On retrouve l'empreinte par le nom, puis on efface la ligne : le code ne marche plus. Les fiches restent.
  $emp = aws dynamodb scan --table-name $TableVendeuses `
    --filter-expression "nom = :n" `
    --expression-attribute-values (Json-EnFichier @{ ":n" = @{ S = $Nom.Trim() } } "jaay-nom") `
    --query "Items[0].empreinte.S" --output text
  if (-not $emp -or $emp -eq "None") { Write-Host "Aucune vendeuse « $Nom »." -ForegroundColor Red; return }
  aws dynamodb delete-item --table-name $TableVendeuses --key (Json-EnFichier @{ empreinte = @{ S = $emp } } "jaay-cle")
  if ($LASTEXITCODE -eq 0) { Write-Host "Vendeuse « $Nom » retirée : son code ne marche plus." -ForegroundColor Green }
}
