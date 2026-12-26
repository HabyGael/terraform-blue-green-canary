# test.tfvars : les valeurs de l'environnement de TEST. Même code que la prod, d'autres valeurs.
prenom        = "haby"
environnement = "test" # dans chaque nom : moulin-<prénom>-test-…
surveillance  = false  # personne n'est réveillé pour le test ; 3 conteneurs au lieu de 6
courriel      = "garde@vieux-moulin.local"
type_instance = "t3.micro"

version_blue  = "1.0"
version_green = "1.0"
poids_green   = 0

# D'autres ports que la prod : les deux environnements tournent en même temps
port_boutique = 8081
port_test     = 8091
