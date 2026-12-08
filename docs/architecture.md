# Architecture de Jaay

```
Vendeuse (téléphone) ──photo + vocal──▶ Lambda dépôt (URL présignée) ──▶ S3 entrees/
        S3 entrees/ ──photo──▶ Lambda vision ──▶ Rekognition ──▶ rayon proposé
        S3 entrees/ ──vocal──▶ Lambda écoute ──▶ Transcribe ──▶ produit, prix, unité
                         DynamoDB jaay-produits (statut : brouillon)
                         Lambda rédaction ──▶ Bedrock ──▶ description
                         Page de validation : la vendeuse publie (statut : publié)

Client ──HTTPS──▶ CloudFront ──▶ S3 site (vitrine) ──▶ Lambda catalogue ──▶ DynamoDB
Client ──question──▶ Lambda assistant ──▶ Bedrock (produits publiés seulement)
```

IAM donne un rôle limité à chaque fonction ; CloudWatch garde les journaux ; AWS Budgets surveille les 10 $.
