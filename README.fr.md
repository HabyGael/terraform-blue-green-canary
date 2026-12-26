# Déploiement blue-green avec canari · Terraform + Docker

🇬🇧 [English version](README.md)

Projet final du cours **420-N13-BB** (Collège de Bois-de-Boulogne, AEC Spécialiste en solutions infonuagiques, en partenariat avec AWS re/Start).

Le client est la **Microbrasserie du Vieux-Moulin**, une microbrasserie fictive qui a une boutique en ligne. L'objectif : mettre en ligne de nouvelles versions de la boutique **sans coupure**. Une nouvelle version est d'abord montrée à une petite part des clients (un canari). En cas de problème, on peut **revenir en arrière en moins d'une minute**.

Tout tourne en local dans Docker, géré par Terraform, sans compte infonuagique. Un tableau, à la fin, donne l'équivalent AWS de chaque élément.

![Architecture](diagram.fr.png)

## Ce que fait la plateforme

- **Déploiement blue-green** : un répartiteur Traefik est placé devant deux serveurs Apache, *blue* et *green*. La couleur active sert les clients. La couleur inactive reçoit la nouvelle version, qu'on teste sur une entrée séparée (port 8090) avant qu'un client la voie.
- **Canari par poids** : une seule variable, `poids_green` (de 0 à 100), fixe la part du trafic envoyée à green. On passe de 10 % à 50 %, puis à 100 %, en observant à chaque étape. Traefik relit les nouveaux poids en environ 2 secondes sans redémarrer, donc les clients ne voient aucune coupure.
- **Retour en arrière en moins d'une minute** : on remet `poids_green` à 0, puis `plan` et `apply`. Seul le petit conteneur de configuration est remplacé, et les serveurs ne sont pas touchés.
- **Isolation réseau** : blue et green sont seulement sur un réseau Docker interne (`internal = true`), sans port publié. On ne peut les joindre qu'en passant par le répartiteur.
- **Deux environnements, un seul code** : `prod` et `test` sont deux espaces de travail Terraform, chacun avec son propre état et son propre fichier `.tfvars`. Une précondition refuse d'appliquer `test.tfvars` dans l'espace `prod`, et l'inverse.
- **Surveillance en production** : Prometheus lit les mesures du répartiteur et alimente un tableau de bord (visites par minute et par couleur, erreurs 4xx/5xx, santé des serveurs). Une alarme sonne quand moins de 2 serveurs sont en bonne santé pendant 1 minute. Alertmanager envoie alors un courriel FIRING, puis RESOLVED, dans une boîte locale Mailpit. Les mesures sont conservées 14 jours.

| Valeur | Production | Test | Pourquoi |
|---|---|---|---|
| `surveillance` | `true` (6 conteneurs) | `false` (3 conteneurs) | le test n'a pas de clients : une panne n'y est pas urgente |
| Ports | 8080 / 8090 / 9090 / 8025 | 8081 / 8091 | les deux environnements peuvent tourner en même temps |

## Ma part du travail

Le cours fournissait une trousse de départ fonctionnelle : les modules `serveur` et `observabilite`, l'atelier (`atelier/`), les scripts et les pages web. Mon travail consistait à la compléter pour ce client, à la documenter et à la tester :

- **Les valeurs de chaque environnement** dans `prod.tfvars` et `test.tfvars` (surveillance, ports, versions, poids).
- **Les étiquettes** sur chaque conteneur, réseau et volume (`Projet`, `Proprietaire`, `Environnement`), l'équivalent Docker des `default_tags` d'AWS.
- **Le garde-fou du type d'instance** : un bloc `validation` qui n'accepte que `t3.micro` ou `t3.small`.
- **Le bloc `check`** : après chaque apply, il vérifie que la boutique répond 200 et que la page contient le marqueur de santé `moulin-ok` (5 tentatives).
- **Le réglage de l'alarme** : seuil 2 et durée 1 minute. Avec un seuil de 2, l'alarme sonne dès qu'*un seul* serveur tombe, par exemple green pendant un canari. Une minute évite les fausses alertes quand un conteneur est remplacé, et le courriel arrive quand même en environ 1 min 30, bien sous l'exigence de 5 minutes.
- **Les panneaux du tableau de bord**, la conservation des mesures sur 14 jours et la sortie `tableau_de_bord`.
- **Le guide de déploiement** ([DEPLOYMENT.fr.md](DEPLOYMENT.fr.md)) : des commandes à copier-coller, chacune avec le résultat attendu, écrites pour un collègue qui n'a jamais vu le code.
- **Le runbook** ([RUNBOOK.md](RUNBOOK.md)) : ce que fait la personne de garde quand le courriel d'alarme arrive, avec les critères go/no-go d'un canari, les problèmes connus et le correctif durable.
- **Le schéma d'architecture**, fait dans draw.io ([diagram.fr.png](diagram.fr.png)).

## Résultats

- Plan de production : **17 ressources** (test : 13). Le bloc `check` passe sans avertissement.
- À 10 %, `compter.sh 50` a donné environ 45 visites sur blue et 5 sur green. À 50 %, environ 25 / 25.
- **Exercices d'incident** les 16 et 29 novembre 2026. J'ai fait tomber green pendant un canari à 10 % : arrêté avec `docker stop` la première fois, gelé avec `docker pause` la seconde. Chaque fois, l'alarme est passée à FIRING et le courriel est arrivé. Le retour à 0 % a fait disparaître tous les 503 en quelques secondes, puis le courriel RESOLVED est arrivé une fois green réparé.
- Chronologie de l'exercice du 29 novembre : panne à 19 h 57 · FIRING vers 19 h 59 · retour en arrière vers 20 h 02 · RESOLVED à 20 h 04.

## Sur AWS, ce serait…

| Ici (Docker) | Sur AWS |
|---|---|
| Traefik et son partage par poids | Application Load Balancer, deux groupes cibles et un écouteur `forward` avec poids (CodeDeploy blue-green) |
| Les conteneurs blue et green | Deux instances EC2 (t3.micro / t3.small) dans un sous-réseau privé |
| Le réseau interne sans port | Un sous-réseau privé et un groupe de sécurité qui n'accepte que le trafic venant du groupe de sécurité de l'ALB |
| Les espaces de travail, état local | Un état distant dans un compartiment S3, avec verrou |
| L'alarme et le tableau de bord Prometheus | Les métriques CloudWatch (HealthyHostCount, 5xx), une alarme et un tableau de bord |
| Alertmanager et Mailpit | Un sujet SNS avec un abonnement par courriel |
| `docker logs` | CloudWatch Logs, avec l'agent CloudWatch |
| Les étiquettes Docker | Des tags, avec `default_tags` dans le fournisseur aws |

## Le lancer

Prérequis : Docker Desktop. Toutes les commandes se tapent dans l'atelier, qui contient déjà Terraform.

```bash
# Windows : double-clic sur atelier.cmd  ·  macOS/Linux :
bash atelier.sh
bash preparer.sh                       # une fois : fournisseurs et images (< 1 Go)
terraform workspace new prod
terraform plan -var-file=prod.tfvars -out=plan.tfplan
terraform apply plan.tfplan            # boutique : http://localhost:8080
bash compter.sh                        # 20 visites : quelle couleur et quelle version répondent
terraform plan -destroy -var-file=prod.tfvars -out=plan.tfplan && terraform apply plan.tfplan
```

La procédure complète (canari, bascule, retour en arrière, destruction) est dans [DEPLOYMENT.fr.md](DEPLOYMENT.fr.md).

## Structure du dépôt

```
├── main.tf, variables.tf, check.tf, surveillance.tf, outputs.tf, versions.tf
├── prod.tfvars, test.tfvars        les valeurs de chaque environnement
├── modules/serveur                 un serveur web (utilisé pour blue et green)
├── modules/observabilite           Prometheus, Alertmanager, Mailpit
├── pages/                          les versions de la page de la boutique
├── atelier/, atelier.cmd/.sh       l'atelier (Terraform, bash, curl)
├── compter.sh, trafic.sh, inventaire.sh, preparer.sh
├── DEPLOYMENT.fr.md, RUNBOOK.md    le guide et le runbook
└── diagram.png, diagram.fr.png
```

## Technologies

Terraform (espaces de travail, modules, blocs `check`, `validation` et `precondition`) · fournisseur Docker (kreuzwerker/docker) · Traefik v3 · Apache httpd · Prometheus · Alertmanager · Mailpit · Bash

## Crédits

La trousse de départ (modules, atelier, scripts et pages) a été fournie par l'enseignant du cours et est publiée avec son autorisation.
