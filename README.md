# Jaay · la vitrine en ligne des vendeuses du marché Tilène

> Projet pratique Cloud & IA · Orange Digital Center · décembre 2026
> Équipe : Maimouna Diallo (may), Serigne Fallou Mbaye, Atou Diagne

_Jaay_ veut dire « vendre » en wolof. Une vendeuse photographie un produit et dit son prix à voix haute ;
Jaay reconnaît le rayon (Rekognition), lit le prix (Transcribe), rédige une description (Bedrock),
attend l'accord de la vendeuse, puis publie le produit et répond aux clients.

## État d'avancement

| Palier                           | Services          | Pilote | Copilote | Vérificateur | Tampon |
| -------------------------------- | ----------------- | ------ | -------- | ------------ | ------ |
| 1 · Les clés de la maison        | IAM               | may    | Atou     | Fallou       | ☐      |
| 2 · Première vitrine             | EC2               | Atou   | Fallou   | may          | ☐      |
| 3 · La vitrine quitte le serveur | S3 + CloudFront   | Fallou | may      | Atou         | ☐      |
| 4 · Le serveur disparaît         | Lambda + DynamoDB | may    | Atou     | Fallou       | ☐      |
| 5 · Jaay voit                    | Rekognition       | Atou   | Fallou   | may          | ☐      |
| 6 · Jaay écoute                  | Transcribe        | Fallou | may      | Atou         | ☐      |
| 7 · Jaay parle                   | Bedrock           | Atou   | Fallou   | may          | ☐      |

Rôles permanents : **may**, budget, journal des ajustements et README final ; **Fallou**, sécurité et script de nettoyage ; **Atou**, gardien du dépôt.

## Règles du projet

- Une seule région AWS pour tout le projet : **eu-west-1 (Irlande)**, validée en équipe le 11/12/2026. Paris était envisagée, mais Rekognition n'y est pas disponible (voir `docs/journal_ajustements.md`).
- Budget total : **10 $**, surveillé par une alerte AWS Budgets ; toutes les ressources portent l'étiquette `Projet=jaay`.
- **Aucune clé d'accès, aucun mot de passe dans ce dépôt.** Connexion de la CLI avec `aws login` (AWS CLI ≥ 2.32.0).
- Données fictives uniquement.

## Structure du dépôt

```
jaay/
├── README.md            ce fichier : tout refaire sans aide
├── .gitignore           ce qui ne doit jamais partir sur GitHub
├── docs/                journal des ajustements, coûts, architecture, preuves
├── iam/                 une politique JSON par rôle (exigé par l'énoncé)
├── ec2/                 palier 2 : script de données utilisateur
├── vitrine/             la page web (paliers 2 à 7)
├── lambdas/             une fonction par dossier (paliers 4 à 7)
├── deploiement/         commandes ou modèle de déploiement
├── nettoyage/           script qui supprime tout à la fin
└── donnees_test/        photos et messages vocaux de test
```

## Prérequis

- Windows + PowerShell, VS Code, Git, Python 3.12
- AWS CLI version 2.32.0 ou plus : `aws --version`
- Un utilisateur IAM personnel avec MFA, dans le groupe `jaay-dev`

## Refaire le projet pas à pas

_(complété à chaque palier validé)_

### Palier 1 · IAM

À compléter.

### Palier 2 · EC2

À compléter.

## Nettoyage

_(à compléter : `nettoyage/nettoyer.ps1`)_

## Coûts

Voir `docs/couts.md`.
