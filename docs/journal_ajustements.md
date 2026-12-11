# Journal des ajustements et des erreurs

> À chaque problème : date, palier, ce qu'on a fait, le message exact, la cause, la correction.
> Le formateur valorise la démarche itérative : on note tout, même les petites erreurs.

| Date | Palier | Ce qu'on a fait | Message ou problème | Cause | Correction |
|---|---|---|---|---|---|
| 08/12/2026 | 0 | Choix de la région unique | Paris (eu-west-3) envisagée | Rekognition n'a pas de point de terminaison à Paris (doc AWS « Amazon Rekognition endpoints and quotas ») | Région eu-west-1 (Irlande) pour tout le projet |
| 08/12/2026 | 0 | Envoi des dossiers sur GitHub avec `git add */` | `pathspec '*/' did not match any files` | PowerShell ne remplace pas `*/` par la liste des dossiers (seul Git Bash le fait) | Dossiers nommés un par un dans `git add` |
| 08/12/2026 | 0 | Vérification de l'AWS CLI avec `aws --version` | `aws : Le terme « aws » n'est pas reconnu…` | AWS CLI pas installée sur le poste | Installation avec `msiexec.exe /i https://awscli.amazonaws.com/AWSCLIV2.msi`, puis version 2.43.4 vérifiée |
