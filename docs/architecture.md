# Architecture de Jaay

Région unique : **eu-west-1 (Irlande)**. Toutes les ressources portent l'étiquette `Projet=jaay`.

## Le schéma

```mermaid
flowchart LR
  V["👩🏾 Vendeuse<br/>(téléphone)"] -->|"depot.html"| LD["Lambda jaay-depot<br/>(ticket 5 min)"]
  LD -->|"photo + vocal"| E[("S3 jaay-photos-2612<br/>entrees/ (privé)")]
  E -->|"photo .jpg/.png"| LVi["Lambda jaay-vision"] --> RK["Rekognition<br/>étiquettes + modération"]
  E -->|"vocal .m4a…"| LE["Lambda jaay-ecoute"] --> TR["Transcribe fr-FR<br/>+ vocabulaire jaay-marche-fr"]
  LVi -->|"rayon"| DB[("DynamoDB jaay-produits<br/>statut : brouillon")]
  LE -->|"produit, prix, unité"| DB
  V -->|"validation.html + code"| LR["Lambda jaay-redaction"]
  LR -->|"Converse"| BR["Bedrock Nova Lite<br/>+ garde-fou"]
  LR -->|"publie"| DB
  LR -->|"copie la photo"| P[("S3 photos/")]

  C["🛒 Client"] -->|"HTTPS"| CF["CloudFront<br/>(OAC)"]
  CF --> SITE[("S3 jaay-site-2612<br/>index, depot, validation, assistant")]
  CF -->|"/photos/*"| P
  C -->|"index.html"| LC["Lambda jaay-catalogue"] -->|"publiés seulement"| DB
  C -->|"assistant.html"| LA["Lambda jaay-assistant"] -->|"lecture seule"| DB
  LA -->|"Converse"| BR
```

## La même chose en une image (le marché)

| Dans le marché | Dans AWS | Palier |
| :--- | :--- | :--- |
| Les clés de la maison (une par membre, trousseau au coffre) | IAM : utilisateurs + MFA, groupe `jaay-dev`, rôles `jaay-*` ; AWS Budgets (10 $) | 1 |
| La boutique louée jour et nuit (abandonnée ensuite : trop chère) | EC2 t3.micro + nginx (résiliée au palier 3) | 2 |
| L'entrepôt fermé + les livreurs à moto | S3 (privé, chiffré, versionné) + CloudFront (HTTPS, OAC) | 3 |
| Le cahier du marché + les employés qui viennent quand on sonne | DynamoDB `jaay-produits` + Lambdas `jaay-catalogue`, `jaay-depot` | 4 |
| L'œil qui range les photos dans les rayons | Rekognition via Lambda `jaay-vision` | 5 |
| L'oreille qui note le prix dit à voix haute | Transcribe via Lambda `jaay-ecoute` | 6 |
| L'écrivain public, le vendeur du comptoir et le videur | Bedrock (Converse, Nova Lite) via `jaay-redaction` et `jaay-assistant` + garde-fou `jaay-garde-fou` | 7 |

## Le chemin d'un produit

1. La vendeuse ouvre `depot.html`, prend une photo et enregistre un vocal (« bissap séché, mille cinq cents le kilo »).
2. `jaay-depot` lui donne un ticket de 5 minutes pour déposer dans `entrees/<id>/` (privé).
3. S3 sonne `jaay-vision` (photo → rayon) et `jaay-ecoute` (vocal → produit, prix, unité). La fiche est un **brouillon**.
4. Sur `validation.html`, avec son code, la vendeuse demande une description à `jaay-redaction` (Bedrock), la corrige et clique **Publier**. La photo est copiée dans `photos/`, la fiche passe à **publie**.
5. Le client voit le produit sur la vitrine (`jaay-catalogue`) et peut poser une question à `jaay-assistant`, qui ne connaît que les produits publiés.

## Les protections

- **Moindre privilège** : chaque Lambda a son propre rôle avec une politique en ligne (`iam/jaay-lambda-*.json`) ; l'assistant ne peut que lire la table.
- **Rien n'est public sauf la vitrine** : S3 bloque tout accès direct, seul CloudFront (OAC) lit les buckets ; `entrees/` n'est jamais servi.
- **Validation humaine** : l'IA propose, la vendeuse publie (condition DynamoDB « statut = brouillon »).
- **Garde-fou Bedrock** : pas de livraison, pas de remise, sujets du marché seulement, filtre anti-injection ; le message du client va dans un bloc `guardContent`.
- **Zéro clé dans Git** : connexion par `aws login` ; le code vendeuse est donné au déploiement, jamais écrit dans le dépôt.
- **Surveillance** : journaux CloudWatch de chaque Lambda, alerte AWS Budgets à 10 $.
