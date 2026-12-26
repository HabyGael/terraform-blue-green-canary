#!/bin/bash
# preparer.sh : à faire UNE FOIS, EN SÉANCE 8 (dans l'atelier, avec Internet). Télécharge les fournisseurs
# Terraform et les 5 images Docker de la boutique (moins de 1 Go la première fois). Ensuite, un apply prend moins d'une minute.
#   bash preparer.sh
set -e
IMAGES=$(sed -n '/^  images = {/,/^  }/p' main.tf | grep -o '"[^"]*"' | tr -d '"')
echo "1/2 · Les fournisseurs Terraform"
terraform init -input=false >/dev/null && echo "   ok"
echo "2/2 · Les images Docker (la liste est dans main.tf, bloc images)"
for IMAGE in $IMAGES; do
  if docker image inspect "$IMAGE" >/dev/null 2>&1; then echo "   déjà là   $IMAGE"; else echo "   téléchargement   $IMAGE"; docker pull -q "$IMAGE" >/dev/null; fi
done
echo
echo "Prêt. Espaces de travail :"; terraform workspace list
echo "Pour la production : terraform workspace new prod   (la première fois)   ou   terraform workspace select prod"
