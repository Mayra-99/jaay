# Suivi des coûts

Budget total : 10 $ · Taux utilisé : 1 $ = 605,85 F CFA (BCEAO, 3 déc. 2026)

| Palier | Ressource | Mode de facturation | Coût estimé ($) | Coût estimé (F CFA) | Coût réel ($) |
|---|---|---|---|---|---|
| 1 | Utilisateurs, groupe, MFA, politiques IAM | gratuit | 0 | 0 | |
| 1 | Alerte AWS Budgets (sans action automatique) | gratuit | 0 | 0 | |
| 2 | Instance EC2 t3.micro (0,0114 $/h × 730 h) | à l'heure | 8,32 | 5 042 | |
| 2 | Adresse IPv4 publique (0,005 $/h × 730 h) | à l'heure | 3,65 | 2 211 | |
| 2 | Volume EBS gp3 8 Go (0,088 $/Go/mois) | au Go par mois | 0,70 | 427 | |

**Total dépensé à ce jour :** 0 $
## Palier 2 · Ce que coûterait la vitrine sur EC2 pour un mois entier

Prix catalogue AWS en Irlande (eu-west-1), sans crédits gratuits, 730 heures par mois.

**Total : 12,68 $ par mois, soit environ 7 680 F CFA.** C'est plus que tout le budget du projet (10 $).

- Une instance **arrêtée** ne paie plus l'heure de calcul, mais l'adresse IPv4 publique et le volume EBS restent facturés. Seule la **résiliation** arrête tous les frais.
- Gardée 3 jours (72 h) avant sa résiliation au palier 3, l'instance coûte environ 1,25 $ (≈ 757 F CFA).
- Conclusion : un serveur allumé jour et nuit coûte trop cher pour une vitrine. D'où le passage à S3 + CloudFront au palier 3.