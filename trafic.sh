#!/bin/bash
# trafic.sh : envoie des visites à la boutique, avec quelques erreurs 404, pour remplir le tableau de bord.
# Dans l'atelier, depuis le dossier du projet :   bash trafic.sh          (≈ 3 minutes ; Ctrl + C pour arrêter)
URL=$(terraform output -raw adresse_boutique 2>/dev/null) || { echo "Pas d'adresse : terraform apply d'abord"; exit 1; }
URL=${URL/localhost/${MOULIN_HOTE:-localhost}}
echo "Visites vers $URL (Ctrl + C pour arrêter)"
for i in $(seq 360); do
  if [ $((i % 12)) -eq 0 ]; then CHEMIN="/fut-introuvable"; else CHEMIN="/"; fi
  CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 5 "$URL$CHEMIN")
  printf "%s %s %s\n" "$(date +%H:%M:%S)" "$CODE" "$CHEMIN"
  sleep 0.5
done | awk '{print} {n[$2]++} END {print "\nBilan par code HTTP :"; for (c in n) print "  " c " : " n[c]}'
