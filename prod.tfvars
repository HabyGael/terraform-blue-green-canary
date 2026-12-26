# prod.tfvars : les valeurs de la PRODUCTION.
# terraform workspace select prod   puis   terraform plan -var-file=prod.tfvars -out=plan.tfplan

prenom        = "haby"
environnement = "prod"
surveillance  = true                       # la production est surveillée : mesures, alarme, courriel
courriel      = "garde@vieux-moulin.local" # la boîte de l'environnement attrape tout : aucun courriel ne sort de l'ordinateur
type_instance = "t3.micro"

version_blue  = "2.0"
version_green = "2.0"
poids_green   = 0

# Les ports de votre ordinateur (changez-les si un autre logiciel les utilise déjà)
port_boutique = 8080
port_test     = 8090 # l'entrée de test : la couleur sans clients
port_mesures  = 9090
port_courriel = 8025

revision = "a" # la version de la trousse : ne pas modifier
