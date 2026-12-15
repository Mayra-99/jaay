# ==============================================================
# Jaay · Palier 6 · Test des 10 vocaux (preuve 8/10 prix + unité)
# Usage :  .\deploiement\palier6_test_vocaux.ps1 -Serie avec
#          .\deploiement\palier6_test_vocaux.ps1 -Serie avec -LectureSeule   (relire sans redéposer)
# Chaque vocal est déposé comme une vendeuse : entrees/<serie>-<num>/vocal.m4a
# puis on lit la fiche <serie>-<num> dans jaay-produits et on compare à attendu.csv.
# ==============================================================
param([string]$Serie = "avec", [switch]$LectureSeule)
 
$env:AWS_PROFILE = "jaay"
$env:AWS_REGION  = "eu-west-1"
$env:PYTHONUTF8  = "1"                                  # accents corrects dans les réponses AWS
chcp 65001 | Out-Null
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$photos  = "jaay-photos-2612"
$attendu = Import-Csv donnees_test\vocaux\attendu.csv -Delimiter ";" -Encoding UTF8
New-Item -ItemType Directory -Force build | Out-Null
 
# ---------- 1. Déposer les 10 vocaux (comme 10 vendeuses) ----------
if (-not $LectureSeule) {
  foreach ($l in $attendu) {
    $num = $l.fichier.Substring(6, 2)                    # vocal_01.m4a -> 01
    aws s3 cp "donnees_test\vocaux\$($l.fichier)" "s3://$photos/entrees/$Serie-$num/vocal.m4a" --only-show-errors
  }
  Write-Host "10 vocaux deposes. Transcribe travaille, on attend 2 minutes..."
  Start-Sleep -Seconds 120
}
 
# ---------- 2. Lire les 10 fiches et comparer ----------
$lignes = foreach ($l in $attendu) {
  $num = $l.fichier.Substring(6, 2)
  [IO.File]::WriteAllText((Join-Path $PWD "build\cle.json"), '{"id":{"S":"' + "$Serie-$num" + '"}}')
  $f = (aws dynamodb get-item --table-name jaay-produits --key file://build/cle.json --output json | Out-String | ConvertFrom-Json).Item
  $prix  = $f.prix.N
  $unite = $f.unite.S
  if (($prix -eq $l.prix) -and ($unite -eq $l.unite)) { $etat = "OK" } else { $etat = "RATE" }
  [pscustomobject]@{
    vocal   = $num
    entendu = $f.transcription.S
    produit = $f.produit.S
    prix    = $prix
    unite   = $unite
    attendu = "$($l.prix) $($l.unite)"
    etat    = $etat
  }
}
$lignes | Format-Table -AutoSize -Wrap
$score = @($lignes | Where-Object etat -eq "OK").Count
Write-Host "Serie $Serie : prix + unite corrects = $score / 10"
 