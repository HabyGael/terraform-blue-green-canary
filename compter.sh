#!/bin/bash
# compter.sh : 20 visites de la boutique ; combien de clients voient chaque version ?
# Dans l'atelier, depuis le dossier du projet :   bash compter.sh        (ou : bash compter.sh 50  pour 50 visites)
#   bash compter.sh 5 test : 5 visites de l'ENTRÉE DE TEST (la couleur sans clients)
N=${1:-20}
URL=$(terraform output -raw "adresse_${2:-boutique}" 2>/dev/null) || { echo "Pas d'adresse : terraform apply d'abord (dans le bon espace de travail)"; exit 1; }
URL=${URL/localhost/${MOULIN_HOTE:-localhost}} # dans l'atelier, l'ordinateur s'appelle host.docker.internal
for i in $(seq "$N"); do
  curl -s --max-time 5 "$URL" | grep -o "Version [0-9.]* · serveur [a-z]*" || echo "aucune réponse"
done | sort | uniq -c
