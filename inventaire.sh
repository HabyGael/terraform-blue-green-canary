#!/bin/bash
# inventaire.sh : ce qui existe encore dans Docker pour la boutique (conteneurs, volumes, réseaux).
# Après un terraform destroy, les trois listes doivent être VIDES (critère R7). Les images restent : c'est normal.
#   bash inventaire.sh            tout ce qui commence par moulin-
#   bash inventaire.sh prod       seulement l'environnement prod (moulin-<prénom>-prod-…)
FILTRE="^moulin-"; [ -n "${1:-}" ] && FILTRE="^moulin-.*-$1-"
liste() { grep -E "$FILTRE" | sed 's/^/  /' | grep . || echo "  (aucun)"; }
echo "Conteneurs :"; docker ps -a --format '{{.Names}}  ({{.Status}})' | liste
echo "Volumes :";    docker volume ls --format '{{.Name}}' | liste
echo "Réseaux :";    docker network ls --format '{{.Name}}' | liste
