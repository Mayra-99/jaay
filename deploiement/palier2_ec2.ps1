# ==============================================================
# Jaay · Palier 2 · Déploiement de la vitrine sur EC2 (PowerShell)
# Lancé le 12/12/2026 par may, commande par commande.
# Image : on loue un étal (instance), un vigile garde la porte 80
# (groupe de sécurité), un badge permet d'entrer sans clé
# (rôle Session Manager) et un livreur installe la vitrine (user data).
#
# À lancer DEPUIS LA RACINE DU DÉPÔT, connecté avec : aws login --profile jaay
# ATTENTION : run-instances ne se lance qu'UNE fois (sinon plusieurs instances payantes).
# ==============================================================

$env:AWS_PROFILE = "jaay"
$env:AWS_REGION  = "eu-west-1"
# La CLI sous Windows lit les fichiers file:// en cp1252 : on force l'UTF-8 (accents de la vitrine)
$env:AWS_CLI_FILE_ENCODING = "UTF-8"

# ---------- 1. Le badge : rôle IAM + profil d'instance ----------
# Rôle que seul le service EC2 peut porter (iam/confiance-ec2.json)
aws iam create-role --role-name jaay-ec2-ssm --assume-role-policy-document file://iam/confiance-ec2.json --tags Key=Projet,Value=jaay
# Un seul droit : être piloté par Session Manager
aws iam attach-role-policy --role-name jaay-ec2-ssm --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore
# L'étui (profil d'instance) : la console le crée seule, la CLI non
aws iam create-instance-profile --instance-profile-name jaay-ec2-ssm
aws iam add-role-to-instance-profile --instance-profile-name jaay-ec2-ssm --role-name jaay-ec2-ssm

# ---------- 2. Le vigile : groupe de sécurité, port 80 seul ----------
$vpc = aws ec2 describe-vpcs --filters Name=isDefault,Values=true --query "Vpcs[0].VpcId" --output text
$sg  = aws ec2 create-security-group --group-name jaay-web-sg --description "Jaay palier 2 : HTTP public uniquement" --vpc-id $vpc --tag-specifications "ResourceType=security-group,Tags=[{Key=Projet,Value=jaay}]" --query GroupId --output text
# Porte 80 ouverte à tous ; AUCUNE règle pour la porte 22 (SSH)
aws ec2 authorize-security-group-ingress --group-id $sg --protocol tcp --port 80 --cidr 0.0.0.0/0
aws ec2 describe-security-groups --group-ids $sg --query "SecurityGroups[0].IpPermissions"

# ---------- 3. L'étal : instance t3.micro Amazon Linux 2023 ----------
# Avant : vérifier que ec2/userdata.sh est en LF (doit répondre False)
(Get-Content -Raw ec2\userdata.sh) -match "`r"
$ami  = aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 --query Parameter.Value --output text
$inst = aws ec2 run-instances --image-id $ami --instance-type t3.micro --security-group-ids $sg --associate-public-ip-address --iam-instance-profile Name=jaay-ec2-ssm --user-data file://ec2/userdata.sh --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=jaay-vitrine},{Key=Projet,Value=jaay}]" "ResourceType=volume,Tags=[{Key=Projet,Value=jaay}]" --query "Instances[0].InstanceId" --output text
aws ec2 wait instance-running --instance-ids $inst
aws ec2 describe-instances --instance-ids $inst --query "Reservations[0].Instances[0].PublicIpAddress" --output text
# → ouvrir http://ADRESSE_IP sur un téléphone (2-3 min après le démarrage)

# ---------- 4. Entre deux séances ----------
# Arrêter (le disque garde tout, l'IP publique change au redémarrage)
# aws ec2 stop-instances  --instance-ids $inst
# aws ec2 start-instances --instance-ids $inst
# La résiliation (terminate) se fera au palier 3, une fois la vitrine passée sur S3 + CloudFront.
