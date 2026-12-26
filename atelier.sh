#!/bin/bash
# atelier.sh (macOS, Linux) : ouvre l'atelier dans CE dossier.   bash atelier.sh
# Sous Windows : double-cliquez sur atelier.cmd.
cd "$(dirname "$0")" || exit 1
docker info >/dev/null 2>&1 || { echo "Docker ne répond pas : démarrez Docker Desktop, attendez qu'il soit prêt, puis relancez."; exit 1; }
echo "Préparation de l'atelier (la première fois : 1 ou 2 minutes, il faut Internet)..."
docker build -q -t moulin-atelier atelier >/dev/null || { echo "La construction de l'atelier a échoué : vérifiez votre connexion Internet."; exit 1; }
UTILISATEUR=()
if [ "$(uname)" = "Linux" ]; then # sous Linux : les fichiers créés restent à vous
  UTILISATEUR=(--user "$(id -u):$(id -g)" --group-add "$(stat -c %g /var/run/docker.sock)")
fi
exec docker run --rm -it -v "$PWD":/projet -v /var/run/docker.sock:/var/run/docker.sock "${UTILISATEUR[@]}" \
  -e HOME=/projet/.atelier --add-host=host.docker.internal:host-gateway moulin-atelier
