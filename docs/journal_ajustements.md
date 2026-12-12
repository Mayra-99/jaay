# Journal des ajustements et des erreurs

> À chaque problème : date, palier, ce qu'on a fait, le message exact, la cause, la correction.
> Le formateur valorise la démarche itérative : on note tout, même les petites erreurs.

| Date | Palier | Ce qu'on a fait | Message ou problème | Cause | Correction |
|---|---|---|---|---|---|
| 08/12/2026 | 0 | Choix de la région unique | Paris (eu-west-3) envisagée | Rekognition n'a pas de point de terminaison à Paris (doc AWS « Amazon Rekognition endpoints and quotas ») | Région eu-west-1 (Irlande) pour tout le projet |
| 08/12/2026 | 0 | Envoi des dossiers sur GitHub avec `git add */` | `pathspec '*/' did not match any files` | PowerShell ne remplace pas `*/` par la liste des dossiers (seul Git Bash le fait) | Dossiers nommés un par un dans `git add` |
| 08/12/2026 | 0 | Vérification de l'AWS CLI avec `aws --version` | `aws : Le terme « aws » n'est pas reconnu…` | AWS CLI pas installée sur le poste | Installation avec `msiexec.exe /i https://awscli.amazonaws.com/AWSCLIV2.msi`, puis version 2.43.4 vérifiée |
| 11/12/2026 | 1 | Création du compte AWS depuis la page d'inscription habituelle | Compte ouvert en « nouvelle expérience AWS » : connexion par Builder ID, pas d'utilisateur racine, utilisateurs IAM sans accès console, région imposée eu-north-1 | AWS propose désormais par défaut un parcours simplifié qui ne permet pas le palier 1 | Compte laissé de côté (rien créé dedans) ; nouveau compte créé par le parcours « advanced » : https://signin.aws.amazon.com/signup?request_type=register |
| 11/12/2026 | 1 | 2e inscription avec un autre e-mail | « Not eligible for the free plan » : seul le plan payant est proposé | Le plan gratuit n'est accordé qu'une fois par personne (carte, téléphone, identité déjà utilisés) | Plan payant NON confirmé ; compte de l'équipe finalement ouvert en « advanced » par may (racine = son e-mail) |
| 11/12/2026 | 1 | Activation de la MFA du compte racine | « Code MFA invalide » | Codes saisis trop lentement / QR code partagé en capture d'écran | Annulation, téléphone à l'heure automatique, nouveau QR code scanné directement, jamais partagé |
| 11/12/2026 | 1 | Nettoyage de l'appli d'authentification | Les entrées « racine » et « may » supprimées de Google Authenticator : plus de code MFA | Suppression faite en pensant que l'entrée ne servait plus après l'activation | Racine récupéré par « autres facteurs » (e-mail puis SMS), anciennes MFA retirées, nouvelles MFA ajoutées (clé d'accès + appli). Règle : ne jamais supprimer une entrée qui marche |
| 11/12/2026 | 1 | Ajout d'une 2e MFA sur l'utilisateur may | Refus d'ajouter ou de supprimer une MFA | Politique jaay-gerer-ma-mfa : gérer sa MFA exige une session ouverte avec MFA (verrou voulu) | Opération faite depuis le compte racine, puis reconnexion de may avec MFA |
| 11/12/2026 | 1 | Création du bucket de test `jaay-test-refus-XXXX` | `InvalidBucketName` | Les noms de bucket S3 n'acceptent que des minuscules ; `XXXX` gardé en majuscules | Nom en minuscules : `jaay-test-refus-2612` |
| 11/12/2026 | 1 | Activation du tag `Projet` dans Cost allocation tags | Liste des tags définis par l'utilisateur vide | Un nouveau tag met jusqu'à 24 h à apparaître dans la facturation | Tag activé le 12/12/2026 à 12h14 (statut Actif) |
| 11/12/2026 | 1 | `aws login --profile jaay` chez Fallou | Région enregistrée = `n` | Réponse « n » tapée à la question de la région au lieu de `eu-west-1` | `aws configure set region eu-west-1 --profile jaay` |
