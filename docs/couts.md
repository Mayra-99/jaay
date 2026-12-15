# Suivi des coûts

Budget total : 10 $ · Taux utilisé : 1 $ = 605,85 F CFA (BCEAO, 3 déc. 2026)

## Le compte de l'équipe (vérifié le 12/12/2026)

- **Plan gratuit** (« Free plan ») confirmé dans la console : 182 jours restants, fin le 11/06/2027 ou dès que les crédits sont épuisés.
- **Crédits : 120 $ disponibles, 0 $ utilisé** : 100 $ de bienvenue (AWS Free Tier) + 20 $ gagnés en créant le budget (activité « Explore AWS: Set up a cost budget using AWS Budgets »).
- En plan gratuit, quand les crédits sont épuisés, AWS **ferme l'accès au lieu de débiter la carte**.
- Les crédits ne changent pas la règle du projet : **10 $ maximum**, comptés comme si on payait. Le tableau ci-dessous donne donc les prix catalogue, sans crédits.

| Palier | Ressource                                    | Mode de facturation | Coût estimé ($) | Coût estimé (F CFA) | Coût réel ($) |
| ------ | -------------------------------------------- | ------------------- | --------------- | ------------------- | ------------- |
| 1      | Utilisateurs, groupe, MFA, politiques IAM    | gratuit             | 0               | 0                   |               |
| 1      | Alerte AWS Budgets (sans action automatique) | gratuit             | 0               | 0                   |               |
| 2      | Instance EC2 t3.micro (0,0114 $/h × 730 h)   | à l'heure           | 8,32            | 5 042               |               |
| 2      | Adresse IPv4 publique (0,005 $/h × 730 h)    | à l'heure           | 3,65            | 2 211               |               |
| 2      | Volume EBS gp3 8 Go (0,088 $/Go/mois)        | au Go par mois      | 0,70            | 427                 |               |
| 3      | S3 : 2 compartiments, ≈ 230 Ko (0,023 $/Go/mois) | au Go par mois | < 0,01 | < 6 | |
| 3      | CloudFront (offre gratuite : 1 To et 10 millions de requêtes par mois) | au Go livré | 0 | 0 | |

**Total dépensé à ce jour :** 0 $

## Palier 2 · Ce que coûterait la vitrine sur EC2 pour un mois entier

Prix catalogue AWS en Irlande (eu-west-1), sans crédits gratuits, 730 heures par mois.

**Total : 12,68 $ par mois, soit environ 7 680 F CFA.** C'est plus que tout le budget du projet (10 $).

- Une instance **arrêtée** ne paie plus l'heure de calcul, et AWS lui **retire** son adresse IPv4 publique automatique (donc plus de frais d'IP ; elle en reçoit une nouvelle au redémarrage). Seul le volume EBS reste facturé (≈ 0,02 $ par jour). Seule la **résiliation** arrête tous les frais.
- Gardée 3 jours (72 h) avant sa résiliation au palier 3, l'instance coûte environ 1,25 $ (≈ 757 F CFA).
- Conclusion : un serveur allumé jour et nuit coûte trop cher pour une vitrine. D'où le passage à S3 + CloudFront au palier 3.

## Palier 3 · Avant / après

**Sur EC2, la vitrine coûtait 12,68 $ par mois (≈ 7 680 F CFA), que des clients passent ou non ; sur S3 + CloudFront, elle coûte moins d'un centime par mois à notre échelle (≈ 230 Ko stockés, livraison dans l'offre gratuite de CloudFront).**

On ne paie plus une machine allumée, seulement ce qui est stocké et livré.

Palier 4 · Lambda + DynamoDB
Coût du palier 4 : ≈ 0 $. On ne paie qu'à l'appel, et nos volumes restent dans l'offre gratuite permanente.

Lambda : 1 million d'appels et 400 000 Go-secondes gratuits par mois. Un appel au catalogue dure moins d'une seconde avec 128 Mo.
DynamoDB à la demande : 25 Go de stockage gratuits ; nos 6 produits pèsent moins de 2 Ko. Les lectures et écritures coûtent quelques millièmes de dollar pour toute la durée du projet.
S3 entrees/ : quelques photos et vocaux de test, moins d'un centime par mois.
Comparaison : EC2 = 12,68 $ par mois (≈ 7 680 F CFA), allumé même sans client ; Lambda + DynamoDB = quasi 0 $, payé seulement quand un client ou une vendeuse appelle.

## Palier 5 · Rekognition

**Coût d'une photo : 2 appels Rekognition (étiquettes + modération) × 0,001 $ = 0,002 $ ≈ 1,2 F CFA** (1 $ = 605,85 F CFA, BCEAO 3 déc). La Lambda vision et la mise à jour DynamoDB ajoutent moins d'un millième de dollar.

- Nos tests du 15 déc : environ 23 photos → ≈ 0,05 $, pris sur les crédits de l'offre gratuite.
- À l'échelle du marché : 40 vendeuses × 5 photos par jour × 30 jours = 6 000 photos → **≈ 12 $ par mois (≈ 7 300 F CFA)**.
- Garde-fou : la notification ne se déclenche que sur `entrees/` et les formats `.jpg/.jpeg/.png` ; les vocaux ne coûtent rien à Rekognition.
## Palier 6 · Transcribe

### Coût d'un vocal
* **Facturation :** Amazon Transcribe facture à la seconde, sans minimum, au tarif de **0,006 $ / minute** *(tarif affiché pour `us-east-1` sur la page de prix au 15/12/2026 ; le tarif Irlande `eu-west-1` est à confirmer dans l'Explorateur de coûts)*.
* **Coût unitaire :** Un vocal de 10 secondes revient à **≈ 0,001 $** (**≈ 0,6 F CFA**).
* **Options :** Le vocabulaire personnalisé n'entraîne aucun surcoût.

### Estimation des coûts

| Scénario | Volume | Durée totale | Coût estimé | Couverture / Offre |
| :--- | :--- | :--- | :--- | :--- |
| **Tests (15 déc.)** | 21 vocaux (5 à 25 s) | ≈ 4 minutes | ≈ 0,03 $ | Couvert par les **60 min/mois gratuites** (ou crédits AWS) |
| **Échelle marché** | 40 vendeuses × 5 vocaux/j × 30 j (10 s) | 1 000 minutes | **≈ 6 $ / mois** (≈ 3 600 F CFA) | Hors offre gratuite au-delà de 60 min |

* **Compute & Base de données :** Les exécutions de la Lambda (`écoute`, 2 appels par vocal, `< 0,5 s`) et les mises à jour DynamoDB restent intégralement dans l'**offre gratuite AWS**.

### Garde-fou technique
> La notification S3 ne se déclenche **que** sur le préfixe `entrees/` (formats audio) et sur `transcriptions/*.json`. **Une photo ne lance jamais Amazon Transcribe.**

