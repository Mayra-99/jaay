# ==============================================================
# Jaay · Palier 5 · La preuve des 10 photos
# Ranger les photos dans donnees_test\photos\ avec ce nom :
#     <rayon attendu>_<nom>.jpg
#   rayon attendu = fruits | epices | tissus | artisanat | cosmetiques | rien
#   exemples : fruits_mangues.jpg, epices_bissap.jpg, tissus_wax.jpg, rien_mur.jpg
# Le script dépose chaque photo dans entrees/, attend le contrôleur,
# lit la fiche créée et écrit le tableau docs\p5_resultats_photos.md
# Coût : 2 appels Rekognition par photo ≈ 0,002 $ (offre gratuite : 1 000 images/mois)
# ==============================================================
$env:AWS_PROFILE = "jaay"; $env:AWS_REGION = "eu-west-1"
$env:PYTHONUTF8 = "1"                                  # demander à l'AWS CLI d'écrire en UTF-8
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$photos = "jaay-photos-2612"
$attendu = @{ fruits = "fruits et legumes"; epices = "epices"; tissus = "tissus";
              artisanat = "artisanat"; cosmetiques = "cosmetiques"; rien = "a verifier" }
# Tâche 3 : 1er passage = 5/11 alors que 4 rayons étaient JUSTES (« cosm�tiques ») :
# l'AWS CLI Windows n'écrit pas toujours en UTF-8, l'accent devient « � » et la comparaison échoue.
# On compare donc sur un MORCEAU du mot SANS lettre accentuée : plus de piège d'encodage.
$morceau = @{ fruits = "fruits"; epices = "pices"; tissus = "tissus";
              artisanat = "artisanat"; cosmetiques = "tiques"; rien = "rifier" }

# Enlever les accents pour comparer sans piège d'encodage (« épices » -> « epices »)
function SansAccent([string]$t) {
  -join ($t.Normalize([Text.NormalizationForm]::FormD).ToCharArray() |
    Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne "NonSpacingMark" })
}

New-Item -ItemType Directory -Force build | Out-Null
$serie = Get-Date -Format "HHmmss"                    # un lot = un nom unique (pas de doublon)
$lignes = @("| Photo | Rayon attendu | Rayon proposé | Signalement | Étiquettes (confiance) | OK ? |", "|---|---|---|---|---|---|")
$bons = 0; $total = 0
foreach ($f in Get-ChildItem donnees_test\photos\*.* -Include *.jpg,*.jpeg,*.png) {
  $prefixe = $f.BaseName.Split("_")[0]
  if (-not $attendu.ContainsKey($prefixe)) { Write-Host "ignoré (nom sans rayon) : $($f.Name)"; continue }
  $id = "test$serie-$($f.BaseName)".ToLower()
  aws s3 cp $f.FullName "s3://$photos/entrees/$id/photo$($f.Extension.ToLower())" | Out-Null
  # Attendre la fiche (au plus 30 s)
  $fiche = $null
  for ($i = 0; $i -lt 10 -and -not $fiche; $i++) {
    Start-Sleep -Seconds 3
    # La clé passe par un petit fichier : PowerShell 5.1 abîme les guillemets du JSON en ligne
    [IO.File]::WriteAllText((Join-Path $PWD "build\cle.json"), "{`"id`":{`"S`":`"$id`"}}")
    $json = aws dynamodb get-item --table-name jaay-produits --key file://build/cle.json --output json | Out-String
    if ($json.Trim()) { $fiche = ($json | ConvertFrom-Json).Item }
  }
  $total++
  if (-not $fiche) { $lignes += "| $($f.Name) | $($attendu[$prefixe]) | (pas de fiche) | | | ❌ |"; continue }
  $rayon = $fiche.rayon.S
  $signal = $fiche.signalement.S
  $etiq = ($fiche.etiquettes.L | ForEach-Object { $_.S }) -join ", "
  $ok = $rayon -like "*$($morceau[$prefixe])*"
  if ($prefixe -eq "rien") { $ok = [bool]$signal }   # une photo sans produit doit être SIGNALÉE
  if ($ok) { $bons++ }
  $lignes += "| $($f.Name) | $($attendu[$prefixe]) | $rayon | $signal | $etiq | $(if ($ok) {'✅'} else {'❌'}) |"
  Write-Host "$($f.Name) -> $rayon $(if ($signal) {"[$signal]"}) $(if ($ok) {'OK'} else {'RATÉ'})"
}
$lignes += ""; $lignes += "**Résultat : $bons / $total** (objectif : au moins 8 sur 10, et la photo sans produit signalée)"
[IO.File]::WriteAllText((Join-Path $PWD "docs\p5_resultats_photos.md"), ($lignes -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))
Write-Host "Résultat : $bons / $total  -> docs\p5_resultats_photos.md"
