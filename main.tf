# main.tf : la boutique du Vieux-Moulin, sur votre ordinateur. Un répartiteur de charge devant deux serveurs (blue et green),
# un canari par poids, deux réseaux (le pare-feu en chaîne), et les images Docker utilisées.

locals {
  nom = "moulin-${var.prenom}-${var.environnement}" # ex. moulin-melanie-prod : le début de chaque nom

  # Les étiquettes posées sur TOUS les conteneurs, réseaux et volumes (comme les default_tags d'AWS).
  # On les voit avec : docker ps --filter "label=Projet=moulin"

  etiquettes = {
    Projet        = "moulin"
    Proprietaire  = var.prenom
    Environnement = var.environnement
  }

  # L'adresse de la boutique VUE DE L'ATELIER (pour le bloc check et les scripts)
  adresse_atelier = "http://${var.adresse_hote}:${var.port_boutique}"

  # Les images, avec leur version exacte : tout le monde a les mêmes (bash preparer.sh les télécharge à l'avance).
  images = {
    web         = "httpd:2.4-alpine"
    repartiteur = "traefik:v3.5.3"
    mesures     = "prom/prometheus:v3.5.0"
    alertes     = "prom/alertmanager:v0.28.1"
    courriel    = "axllent/mailpit:v1.27.10"
  }
}

# ── Le garde-fou de l'environnement : l'espace de travail et le fichier .tfvars doivent dire la même chose ──
# Il empêche d'appliquer test.tfvars dans l'état de la production (ou l'inverse).
resource "terraform_data" "garde_environnement" {
  lifecycle {
    precondition {
      condition     = terraform.workspace == var.environnement
      error_message = "Vous êtes dans l'espace de travail « ${terraform.workspace} » avec le fichier de l'environnement « ${var.environnement} ». Faites : terraform workspace select ${var.environnement}"
    }
  }
}

resource "docker_image" "image" {
  for_each     = local.images
  name         = each.value
  keep_locally = true # terraform destroy garde l'image sur l'ordinateur : le prochain apply est rapide
}

# ── Le pare-feu en chaîne : deux réseaux ──────────────────────────────────────────────────────────────────
# « public » : le seul qui a des ports ouverts sur votre ordinateur.
# « interne » : internal = true, aucun port, aucune sortie. Les serveurs blue et green ne sont QUE là :
# on ne peut les joindre qu'en passant par le répartiteur.
resource "docker_network" "public" {
  name = "${local.nom}-public"
  dynamic "labels" {
    for_each = local.etiquettes
    content {
      label = labels.key
      value = labels.value
    }
  }
}

resource "docker_network" "interne" {
  name     = "${local.nom}-interne"
  internal = true
  dynamic "labels" {
    for_each = local.etiquettes
    content {
      label = labels.key
      value = labels.value
    }
  }
}

# ── Les deux serveurs : le MÊME module, appelé deux fois ─────────────────────────────────────────────────
module "blue" {
  source        = "./modules/serveur"
  nom           = local.nom
  couleur       = "blue"
  version_site  = var.version_blue
  type_instance = var.type_instance
  image         = docker_image.image["web"].image_id
  reseau        = docker_network.interne.name
  etiquettes    = local.etiquettes
}

module "green" {
  source        = "./modules/serveur"
  nom           = local.nom
  couleur       = "green"
  version_site  = var.version_green
  type_instance = var.type_instance
  image         = docker_image.image["web"].image_id
  reseau        = docker_network.interne.name
  etiquettes    = local.etiquettes
}

# ── Le répartiteur (Traefik) et le partage du trafic ─────────────────────────────────────────────────────
# Le partage est un fichier que le répartiteur relit DÈS qu'il change, sans redémarrer : aucune coupure.
# Le canari et le retour en arrière : une seule variable, poids_green (0 à 100).
locals {
  sonde = { path = "/", interval = "5s", timeout = "2s" } # chaque serveur est sondé toutes les 5 secondes
  # L'entrée de test (port_test) mène toujours à la couleur SANS clients : on y vérifie une nouvelle version avant la bascule.
  sans_clients = var.poids_green <= 50 ? "green" : "blue"
  partage = yamlencode({
    http = {
      routers = {
        boutique = { rule = "PathPrefix(`/`)", entryPoints = ["web"], service = "boutique" }
        test     = { rule = "PathPrefix(`/`)", entryPoints = ["test"], service = local.sans_clients }
      }
      services = {
        boutique = {
          weighted = {
            services = [
              { name = "blue", weight = 100 - var.poids_green },
              { name = "green", weight = var.poids_green },
            ]
          }
        }
        blue  = { loadBalancer = { servers = [{ url = "http://${module.blue.nom}:80" }], healthCheck = local.sonde } }
        green = { loadBalancer = { servers = [{ url = "http://${module.green.nom}:80" }], healthCheck = local.sonde } }
      }
    }
  })
}

resource "docker_volume" "partage" {
  name = "${local.nom}-partage"
  dynamic "labels" {
    for_each = local.etiquettes
    content {
      label = labels.key
      value = labels.value
    }
  }
}

# Un petit conteneur qui dépose le partage dans le volume, puis s'arrête (il est remplacé à chaque changement de poids).
resource "docker_container" "partage" {
  name     = "${local.nom}-partage"
  image    = docker_image.image["web"].image_id
  command  = ["sh", "-c", "cp /tmp/partage.yml /partage/.nouveau && mv /partage/.nouveau /partage/partage.yml && echo 'Partage applique'"]
  must_run = false
  restart  = "no"
  upload {
    file    = "/tmp/partage.yml"
    content = local.partage
  }
  volumes {
    volume_name    = docker_volume.partage.name
    container_path = "/partage"
  }
  dynamic "labels" {
    for_each = local.etiquettes
    content {
      label = labels.key
      value = labels.value
    }
  }
}

resource "docker_container" "repartiteur" {
  name       = "${local.nom}-repartiteur"
  image      = docker_image.image["repartiteur"].image_id
  entrypoint = ["/usr/local/bin/traefik"]
  command = [
    "--entryPoints.web.address=:80",
    "--entryPoints.test.address=:81", # l'entrée de test : la couleur sans clients
    "--entryPoints.metriques.address=:8082",
    "--metrics.prometheus.entryPoint=metriques",
    "--metrics.prometheus.addServicesLabels=true",
    "--providers.file.directory=/partage",
    "--providers.file.watch=true",
    "--ping=true",
    "--ping.entryPoint=metriques",
    "--log.level=WARN",
  ]
  restart = "unless-stopped"

  # Terraform attend que le répartiteur soit prêt avant de passer au bloc check.
  healthcheck {
    test         = ["CMD", "traefik", "healthcheck", "--ping=true", "--ping.entryPoint=metriques", "--entryPoints.metriques.address=:8082"]
    interval     = "2s"
    timeout      = "2s"
    retries      = 10
    start_period = "1s"
  }
  wait         = true
  wait_timeout = 60
  ports {
    internal = 80
    external = var.port_boutique
  }
  ports {
    internal = 81
    external = var.port_test
  }
  networks_advanced {
    name = docker_network.public.name
  }
  networks_advanced {
    name = docker_network.interne.name
  }
  volumes {
    volume_name    = docker_volume.partage.name
    container_path = "/partage"
    read_only      = true
  }
  dynamic "labels" {
    for_each = local.etiquettes
    content {
      label = labels.key
      value = labels.value
    }
  }
  depends_on = [docker_container.partage]
}
