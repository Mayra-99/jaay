#!/bin/bash
# ==============================================================
# Jaay · Palier 2 · Données utilisateur (user data) de l'instance
# Ce script tourne UNE SEULE FOIS, en root, au premier démarrage.
# Image : un livreur qui arrive dans une cuisine vide, installe le
# four (nginx), pose le menu (index.html) et allume la lumière.
# ATTENTION Windows : enregistrer ce fichier en fin de ligne "LF"
# (en bas à droite de VS Code), sinon bash plante sur les "\r".
# ==============================================================
set -euxo pipefail                 # arrêter au moindre problème, tout journaliser

dnf install -y nginx               # installer le serveur web (Amazon Linux 2023 utilise dnf)

# Écrire la page d'accueil : 5 produits fictifs du marché Tilène
cat > /usr/share/nginx/html/index.html <<'HTML'
<!DOCTYPE html>
<html lang="fr">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Jaay · Marché Tilène</title>
  <style>
    body { font-family: sans-serif; margin: 0; background: #fff8ef; color: #222; }
    header { background: #e07a1f; color: #fff; padding: 16px; text-align: center; }
    main { display: grid; gap: 12px; padding: 12px; grid-template-columns: repeat(auto-fit, minmax(160px, 1fr)); }
    .produit { background: #fff; border-radius: 10px; padding: 12px; box-shadow: 0 1px 4px #0002; }
    .prix { font-weight: bold; color: #b5490b; }
    footer { text-align: center; font-size: 12px; padding: 12px; color: #666; }
  </style>
</head>
<body>
  <header><h1>Jaay</h1><p>La vitrine des vendeuses du marché Tilène</p></header>
  <main>
    <div class="produit"><h2>Bissap séché</h2><p>Rayon : épices</p><p class="prix">1 500 F le kilo</p><p>Vendeuse : Awa</p></div>
    <div class="produit"><h2>Mangues de Casamance</h2><p>Rayon : fruits et légumes</p><p class="prix">1 000 F le kilo</p><p>Vendeuse : Fatou</p></div>
    <div class="produit"><h2>Pagne wax</h2><p>Rayon : tissus</p><p class="prix">6 000 F les 6 yards</p><p>Vendeuse : Ndeye</p></div>
    <div class="produit"><h2>Panier en osier</h2><p>Rayon : artisanat</p><p class="prix">4 000 F la pièce</p><p>Vendeuse : Khady</p></div>
    <div class="produit"><h2>Beurre de karité</h2><p>Rayon : cosmétiques</p><p class="prix">2 000 F le pot</p><p>Vendeuse : Mariama</p></div>
  </main>
  <footer>Palier 2 · servie par une instance EC2 (nginx)</footer>
</body>
</html>
HTML

systemctl enable --now nginx       # démarrer nginx maintenant ET à chaque redémarrage
