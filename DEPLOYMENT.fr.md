# Microbrasserie du Vieux-Moulin · plateforme en ligne · haby

Pour : un collègue qui n'a jamais vu ce code et doit le déployer seul.
Règle : des commandes à copier-coller, dans l'ordre, et ce qu'on doit voir après chacune.
Toutes les commandes se tapent dans l'atelier (invite `atelier:/projet$`), pas directement dans cmd.

## 1. L'architecture
- Le schéma : `diagram.fr.png`, fait dans draw.io (l'ordinateur · Docker · réseau public · réseau interne · répartiteur ·
  blue et green · mesures · alertes · courriel · les deux espaces de travail).
- **Un répartiteur et deux couleurs** : Traefik est placé devant deux serveurs web, blue et green. La couleur active reçoit
  les clients ; la couleur inactive reçoit la nouvelle version, qu'on teste sans exposer les clients. Une variable
  (`poids_green`, de 0 à 100) décide quelle part des clients va à green : on peut faire un canari (10 %), basculer (100 %)
  et revenir en arrière en quelques secondes, sans coupure, puisque l'ancienne version reste en marche sur l'autre couleur.
  Les couleurs alternent : après une bascule, green a les clients et la prochaine version ira sur blue.
- **Deux réseaux** : le réseau public permet aux clients d'atteindre le répartiteur (seul conteneur de la boutique avec
  des ports : 8080 et 8090). Le réseau interne (`internal = true`) relie Traefik à blue et green, qui n'ont aucun port publié :
  on ne peut les joindre qu'en passant par le répartiteur (besoin B7, la sécurité).
- **Deux espaces de travail** (`prod` et `test`) : chaque environnement a son propre état, et on gère ses ressources
  séparément. Un `destroy` ou une erreur dans le test ne touche jamais la production. Un garde-fou (`main.tf`,
  `garde_environnement`) refuse d'appliquer `test.tfvars` dans l'espace `prod`, et l'inverse.
- **Ce qui diffère entre test et production** : le même code et la même architecture, mais un fichier de valeurs par
  environnement (`prod.tfvars`, `test.tfvars`) :

  | Valeur | Production | Test | Pourquoi |
  |---|---|---|---|
  | `surveillance` | `true` | `false` | le test n'a pas de clients : une panne n'y est pas urgente et ne doit réveiller personne ; 3 conteneurs au lieu de 6 (moins de mémoire ; sur AWS, moins de coûts CloudWatch) |
  | `port_boutique` / `port_test` | 8080 / 8090 | 8081 / 8091 | les deux environnements peuvent tourner en même temps sur le même ordinateur |
  | `port_mesures` / `port_courriel` | 9090 / 8025 | — | pas de surveillance en test |

## 2. Prérequis
- Docker Desktop démarré (la baleine verte).
- L'atelier ouvert dans ce dossier : double-clic sur `atelier.cmd` (Windows), ou `bash atelier.sh` (macOS ou Linux).
- Une fois : `bash preparer.sh` (les fournisseurs Terraform et les 5 images, moins de 1 Go). Vérifier avec `docker images` :
  httpd:2.4-alpine, traefik:v3.5.3, prom/prometheus:v3.5.0, prom/alertmanager:v0.28.1, axllent/mailpit:v1.27.10.
- Les ports libres sur l'ordinateur : 8080, 8090, 9090, 8025 (production) et 8081, 8091 (test). S'ils sont pris
  (`port is already allocated`), les changer dans le `.tfvars`.
- Le courriel : aucun compte. Les alertes vont à `garde@vieux-moulin.local`, une boîte locale (Mailpit) qui attrape tout :
  aucun courriel ne sort de l'ordinateur.
- Les fichiers `.tfvars` se modifient dans le Bloc-notes (Type : Tous les fichiers) puis Ctrl + S, ou dans l'atelier
  avec `sed -i`. Vérifier ensuite avec `grep -v "^#" prod.tfvars`.

## 3. Initialiser (une fois par environnement)
    terraform init
    terraform workspace new prod      # puis, les fois suivantes : terraform workspace select prod
    terraform workspace new test      # puis, les fois suivantes : terraform workspace select test
    terraform workspace list
Ce qu'on doit voir : `Terraform has been successfully initialized!`, puis `Created and switched to workspace "prod"!`
(et "test"), puis la liste `default`, `prod`, `test`, avec une étoile devant l'espace courant.

## 4. Déployer la production
    terraform workspace select prod
    terraform plan -var-file=prod.tfvars -out=plan.tfplan     # attendu : Plan: 17 to add, 0 to change, 0 to destroy
    terraform apply plan.tfplan                               # attendu : Apply complete! Resources: 17 added
Lire le plan avant l'apply : 6 conteneurs `moulin-haby-prod-` (repartiteur, blue, green, mesures, alertes, courriel), plus
le petit conteneur `partage` (il dépose le partage des poids, puis s'arrête), avec les étiquettes Projet = moulin,
Proprietaire = haby, Environnement = prod. Au premier plan, le check affiche deux « known after apply » : normal, rien ne
tourne encore. À l'apply, il doit passer sans aucun avertissement.

Vérifier :
- **Le check** : la fin de l'apply affiche `data.http.page: Read complete`, sans « Check block assertion failed »
  ni « Error making request ».
- **La boutique** : http://localhost:8080 dans le navigateur (la Microbrasserie, « Version 2.0 · serveur blue »).
- **Les clients** : `bash compter.sh` → `20 Version 2.0 · serveur blue`.
- **Le tableau de bord** : `terraform output -raw tableau_de_bord`, ouvert dans le navigateur. 4 panneaux : visites par
  minute et par couleur, erreurs par minute (4xx et 5xx), serveurs en bonne santé (blue = 1, green = 1), alarmes qui sonnent.
  Pour le remplir : `bash trafic.sh` (3 minutes de visites, avec quelques 404 voulus).
- **La page des alarmes** : http://localhost:9090/alerts → `moulin-haby-prod-serveur-malade`, INACTIVE (vert).
- **Le courriel** : http://localhost:8025 → vide tant qu'aucune alarme n'a sonné.
- **Ce que Terraform gère** : `terraform state list`.
- **Les journaux d'Apache**, au besoin : `docker logs moulin-haby-prod-blue --tail 20` (ou `-green`) : une ligne par
  requête, avec son code (200) ; on y voit aussi les sondes du répartiteur, toutes les 5 secondes.

Déployer le test (même code, autre espace de travail) :
    terraform workspace select test
    terraform plan -var-file=test.tfvars -out=plan.tfplan     # attendu : Plan: 13 to add (pas de surveillance)
    terraform apply plan.tfplan                               # boutique de test : http://localhost:8081
    terraform workspace select prod                           # revenir tout de suite en production

## 5. Mettre en ligne une nouvelle version (canari, puis bascule)
Exemple : blue a les clients (`poids_green = 0`), la nouvelle version 2.1 (`pages/v2.1.html`) va sur green.

1. **Sur la couleur inactive** : identifier la couleur sans clients (`terraform output partage` : « entrée de test : green »).
   Dans `prod.tfvars`, changer seulement sa version (`version_green = "2.1"`), en laissant `poids_green = 0`.
       terraform plan -var-file=prod.tfvars -out=plan.tfplan   # attendu : -/+ module.green.docker_container.serveur SEULEMENT
       terraform apply plan.tfplan
   Le client ne voit rien : green ne reçoit aucun client (poids 0) ; blue n'est pas touché.
2. **Tester avant les clients**, sur l'entrée de test (la couleur sans clients) : http://localhost:8090 (Ctrl + F5) et
   `bash compter.sh 5 test` → `Version 2.1 · serveur green`. Vérifier le contenu (prix, textes) et l'absence d'avertissement
   du check au plan suivant.
3. **Canari à 10 %** : `poids_green = 10`, plan (attendu : -/+ docker_container.partage seulement), apply, attendre 5 secondes,
   puis `bash compter.sh 50` → environ 45 blue (2.0) et 5 green (2.1).
4. **Décider à chaque étape** (observer 2 à 5 minutes, avec `bash trafic.sh` pour du trafic) ; si go, passer à 50 %
   (`poids_green = 50`, même plan, `bash compter.sh 50` → environ 25 / 25), observer de nouveau, puis bascule (étape 5). Les critères, à chaque étape :
   - **go** si : l'alarme reste INACTIVE, aucun courriel, green = 1 sur le tableau de bord, pas de 503 ni de 500,
     `compter.sh` sans « aucune réponse », le check sans avertissement, et la page juste (prix, textes) ;
   - **no-go** sinon, ou dans le doute : retour en arrière (section 6), puis RUNBOOK.md.
5. **Bascule** : `poids_green = 100`, plan (-/+ docker_container.partage seulement), apply, attendre 5 secondes,
   `bash compter.sh` → 100 % green (2.1). Blue garde l'ancienne version : il permet encore de revenir en arrière.
   Désormais green est la couleur active ; la prochaine version ira sur blue (`version_blue`), et son canari se fera avec
   `poids_green = 90` (10 % sur blue).

## 6. Revenir en arrière (moins d'une minute)
    sed -i 's/^poids_green .*/poids_green   = 0/' prod.tfvars
    terraform plan -var-file=prod.tfvars -out=plan.tfplan
    terraform apply plan.tfplan
    bash compter.sh 50                 # après 5 secondes : 50 × serveur blue
Ce que le plan doit montrer : `-/+ docker_container.partage` (le petit conteneur qui dépose `partage.yml` : blue 100 %,
green 0 %), et rien d'autre (sauf green recréé s'il était arrêté). Les serveurs ne sont pas touchés : Traefik relit le
nouveau fichier à chaud (environ 2 secondes), sans coupure.
(Si green avait les clients depuis une bascule, revenir à blue = la même commande ; si c'est blue qui porte la nouvelle
version, `poids_green = 100`.)
Testé le 16 novembre 2026 (green arrêté) et le 29 novembre 2026 (green gelé avec `docker pause`) : canari 10 %, alarme
FIRING et courriel, retour à 0 en quelques secondes, plus aucun 503, puis courriel RESOLVED une fois green réparé.
La suite d'un incident : RUNBOOK.md.

## 7. Détruire
    terraform workspace select prod
    terraform plan -destroy -var-file=prod.tfvars -out=plan.tfplan   # attendu : 17 to destroy
    terraform apply plan.tfplan
Vérifier qu'il ne reste rien : `bash inventaire.sh prod` (trois listes « (aucun) ») ; `terraform state list` n'affiche plus rien.
Pour le test : la même chose avec `test` et `test.tfvars` (13 to destroy). Les images Docker restent sur l'ordinateur
(`keep_locally = true`) : le prochain apply est rapide.

## 8. Sur AWS, ce serait…
| Ici (Docker) | Sur AWS | Ce qui change |
|---|---|---|
| Le répartiteur (Traefik) et son partage par poids | Un Application Load Balancer (ALB), deux groupes cibles (blue, green) et un écouteur avec poids ; l'entrée de test = un écouteur de test vers le groupe cible sans clients (CodeDeploy blue-green) | le poids se règle sur l'écouteur (`aws_lb_listener`, `forward` avec `weight`) ; les sondes de santé sont celles des groupes cibles ; l'ALB est payant à l'heure |
| blue et green (Apache dans des conteneurs) | Deux instances EC2 (t3.micro ou t3.small, le garde-fou) dans un sous-réseau privé | une nouvelle version = une nouvelle instance (`user_data_replace_on_change`) ; on paie chaque instance à l'heure, d'où le garde-fou sur la taille |
| Le réseau interne (blue et green sans port) | Un sous-réseau privé et un groupe de sécurité qui n'accepte que le trafic venant du groupe de sécurité de l'ALB (pare-feu en chaîne) | la règle est un `security_group` référencé, plus un simple réseau Docker interne |
| Les espaces de travail (deux états locaux) | Deux états dans un compartiment S3, avec verrou | l'état est partagé par l'équipe et protégé contre deux apply en même temps |
| mesures, alarme et tableau de bord (Prometheus) | CloudWatch : les métriques de l'ALB (HealthyHostCount, 5xx), une alarme, un tableau de bord | les métriques existent sans conteneur à gérer ; la conservation est réglée par CloudWatch |
| alertes (Alertmanager) et courriel (Mailpit) | SNS : un sujet, abonné au courriel de la personne de garde | le courriel part vraiment (il faut confirmer l'abonnement) |
| Les journaux d'Apache (`docker logs`) | CloudWatch Logs, avec l'agent CloudWatch installé sur les instances | les journaux sont gardés et cherchables même si l'instance est remplacée |
| Les étiquettes (labels Docker) | Des tags, posés partout avec `default_tags` dans le fournisseur aws | un tag se change sur place (`~`), alors qu'un label Docker force le remplacement (`-/+`) |
