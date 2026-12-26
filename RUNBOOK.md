# RUNBOOK · Microbrasserie du Vieux-Moulin · haby

Pour : la personne de garde, prévenue par un courriel d'alerte. Elle n'a peut-être pas écrit le code.
Règle : des commandes à copier-coller, dans l'ordre. Le correctif IMMÉDIAT (rétablir le service : protéger les clients,
en moins d'une minute) ; le correctif durable (la cause) se fait après, au calme (annexe E). On ne modifie jamais
la couleur qui a les clients.

## Avant tout
- Docker Desktop démarré (baleine verte), puis l'atelier : double-clic sur `atelier.cmd` dans le dossier
  `moulin-depart\moulin-depart` (toutes les commandes `terraform`, `bash` et `sed` se tapent dans l'atelier, à l'invite `atelier:/projet$`, pas directement dans cmd)
- Choisir l'environnement : `terraform workspace select prod`
- Adresses : `terraform output` · boutique http://localhost:8080 · entrée de test http://localhost:8090 ·
  alarmes http://localhost:9090/alerts · courriel http://localhost:8025 · tableau de bord : `terraform output -raw tableau_de_bord`
- Les journaux d'Apache : `docker logs --tail 50 moulin-haby-prod-green` (ou `moulin-haby-prod-blue`)
- Prévenir : Mathieu Gélinas, copropriétaire, par téléphone d'abord, puis par courriel (la trace écrite)

## R1 · moulin-haby-prod-serveur-malade

**Quand l'utiliser** : le courriel `[FIRING:1] moulin-haby-prod-serveur-malade (critique)` arrive.
L'alarme compte les serveurs en bonne santé (blue + green) selon les sondes du répartiteur (toutes les 5 s) :
elle sonne quand il y en a moins de 2 pendant 1 minute.
Seuil 2 : elle sonne dès qu'UN serveur tombe, par exemple green pendant un canari (avec 1, il faudrait que les deux tombent).
Durée 1 minute : pas de fausse alerte quand un conteneur est remplacé pendant un apply, et un courriel en environ 1 min 30
(la durée + environ 30 s), bien sous les 5 minutes du besoin B5.

**Vérifier** (2 minutes, sans chercher la cause) :
1. http://localhost:9090/alerts : l'alarme est FIRING (rouge).
2. Le tableau de bord : « Serveurs en bonne santé » montre quelle couleur est à 0 (en général green) ;
   « Erreurs par minute » montre des 503 si des clients y sont envoyés.
3. `terraform output partage` : un canari est-il en cours ? (green à plus de 0 % = oui ; green à 0 % = non).
4. `bash compter.sh 50` : des « aucune réponse » = des clients touchés ; quelle couleur répond encore ?

**Agir** · dans l'atelier, dossier `moulin-depart\moulin-depart`, espace de travail prod :

    terraform workspace select prod

*Cas 1 · green est malade pendant un canari* (green à 0 sur le panneau, poids_green plus grand que 0) :
on remet 100 % des clients sur blue.

    sed -i 's/^poids_green .*/poids_green   = 0/' prod.tfvars
    terraform plan -var-file=prod.tfvars -out=plan.tfplan   # attendu : -/+ docker_container.partage (blue 100 %, green 0 %),
                                                            # + green seulement s'il est arrêté (docker stop) ; RIEN sur blue
    terraform apply plan.tfplan

*Cas 2 · blue est malade, green est sain* (blue à 0 et green à 1 sur le panneau, et green porte une version déjà validée) :
on envoie 100 % des clients sur green.

    sed -i 's/^poids_green .*/poids_green   = 100/' prod.tfvars
    terraform plan -var-file=prod.tfvars -out=plan.tfplan   # attendu : -/+ docker_container.partage (blue 0 %, green 100 %),
                                                            # + blue seulement s'il est arrêté (docker stop) ; RIEN sur green
    terraform apply plan.tfplan

*Cas 3 · green est malade, sans clients* (poids_green = 0 déjà ; `bash compter.sh 50` : 50 × serveur blue) :
les clients ne sont pas touchés. Rien à appliquer : prévenir Mathieu, puis chercher la cause au calme (annexe E).

Si le plan montre plus que le partage (et la couleur arrêtée) : ne pas appliquer, relire `prod.tfvars`
(`grep -n -E "poids_green|version_" prod.tfvars`), remettre la ligne, refaire le plan.
Si les deux couleurs sont à 0 : ne rien appliquer, appeler Mathieu tout de suite.

**Confirmer** :
1. Attendre 5 secondes (Traefik relit sa configuration en environ 2 s), puis `bash compter.sh 50` :
   50 × « serveur blue » (cas 1 et 3) ou 50 × « serveur green » (cas 2), et aucune « aucune réponse ».
   S'il en reste, attendre 5 s et recompter une fois.
2. Dès que le serveur malade est réparé (annexe E), la page des alarmes repasse à INACTIVE et le courriel
   `[RESOLVED] moulin-haby-prod-serveur-malade (critique)` arrive dans les 10 à 60 secondes.
   Tant qu'il est malade, l'alarme reste FIRING, mais les clients sont protégés.

**Prévenir et noter** :
- Appeler Mathieu : ce que les clients ont vu, depuis quand, que c'est réglé, la suite. Puis le même message par courriel.
- Noter l'heure : du courriel FIRING, du plan et de l'apply, du retour à 100 % sur la couleur saine, du courriel RESOLVED ;
  et la version en cause.
- Exemple (exercice du 29 novembre 2026, green gelé pendant un canari à 10 %) : panne à 19 h 57 · FIRING vers 19 h 59 ·
  retour à poids_green = 0 vers 20 h 02 · green réparé et RESOLVED à 20 h 04.
- Le serveur malade reste là, sans clients, pour chercher la cause au calme : annexe E.

---

## Annexe A · Go ou no-go pendant un canari (2 à 5 minutes d'observation à chaque étape)

| Où | Go | No-go → R1 · Agir, cas 1 |
|---|---|---|
| Page des alarmes et courriel | INACTIVE, rien de nouveau | PENDING ou FIRING |
| Tableau de bord | green = 1 ; seulement les 404 habituels | green = 0 ; des 503 ou des 500 |
| `bash compter.sh 50` | environ 45 blue / 5 green à 10 %, 25 / 25 à 50 % | des « aucune réponse » |
| `terraform plan` (le check) | aucun avertissement | Warning |
| La page (8090, puis 8080) | bonne version, bon contenu | contenu faux (prix, textes) |

Dans le doute : no-go. Go : étape suivante (10 → 50 → 100) : changer `poids_green` dans `prod.tfvars`,
plan (attendu : -/+ docker_container.partage seulement), apply, `bash compter.sh 50`.

## Annexe B · Un défaut SANS alarme

L'alarme voit un serveur qui ne répond plus, pas une page qui répond mais qui est fausse (un prix erroné, un marqueur
moulin-ok absent : le check affiche alors « Check block assertion failed »). Même geste que R1 · Agir, cas 1 (poids_green = 0),
même confirmation, même prévenir et noter. Aucun courriel n'arrive dans ce cas : c'est une limite de la surveillance.

## Annexe C · Petits problèmes connus

| Symptôme | Correctif |
|---|---|
| Ancienne couleur ou « aucune réponse » juste après l'apply | attendre 5 s, recompter |
| Le navigateur montre l'ancienne version | Ctrl + F5 |
| `No changes` alors que `prod.tfvars` a été modifié | fichier pas enregistré : `grep` pour vérifier, corriger avec `sed -i` dans l'atelier |
| `Resource precondition failed` (espace de travail) | `terraform workspace select prod` |
| `Required plugins are not installed` | commande tapée dans cmd hors de l'atelier : la retaper dans l'atelier (`atelier:/projet$`) |
| `port is already allocated` | changer le port dans `prod.tfvars` |
| L'alarme sonne encore après le recul | normal : le serveur est toujours malade ; les clients sont protégés (annexe E) |

## Annexe D · Fin de journée

    sed -i 's/^poids_green .*/poids_green   = 0/' prod.tfvars
    terraform plan -destroy -var-file=prod.tfvars -out=plan.tfplan   # attendu : 17 to destroy
    terraform apply plan.tfplan
    bash inventaire.sh                                               # attendu : (aucun) trois fois

## Annexe E · Après l'incident : le correctif durable (au calme, hors runbook)

1. Garder le serveur malade sans clients (le poids reste comme après le recul) et ne pas toucher à l'autre couleur.
2. Chercher la cause : `docker ps -a --filter "label=Proprietaire=haby"` (Exited = arrêté ? Paused = gelé ?) ·
   `docker logs --tail 50 moulin-haby-prod-green` (erreurs ?) ·
   `bash compter.sh 5 test` et http://localhost:8090 (bonne version ? marqueur moulin-ok ? bon contenu ?).
3. Réparer selon la cause :
   - gelé : `docker unpause moulin-haby-prod-green` ;
   - arrêté : plan puis apply (le plan le recrée) ;
   - mauvaise version : corriger `version_green`, plan (attendu : -/+ module.green seulement), apply,
     la vérifier sur l'entrée de test (8090), puis refaire un canari à 10 % en surveillant le tableau de bord (annexe A).
