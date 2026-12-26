# modules/serveur/main.tf : UN serveur de la boutique (Apache, dans un conteneur).
# Appelé deux fois dans ../../main.tf (blue et green). Fichier complet : rien à modifier.

terraform {
  required_providers {
    docker = {
      source = "kreuzwerker/docker" # sans cette ligne, Terraform chercherait hashicorp/docker, qui n'existe pas
    }
  }
}

variable "nom" { type = string }
variable "couleur" { type = string }
variable "version_site" { type = string }
variable "type_instance" { type = string }
variable "image" { type = string }
variable "reseau" { type = string }
variable "etiquettes" { type = map(string) }

locals {
  page = file("${path.root}/pages/v${var.version_site}.html")
  # @@VERSION@@ et @@COULEUR@@ sont remplacés dans la page : on voit qui répond.
  contenu = replace(replace(local.page, "@@VERSION@@", var.version_site), "@@COULEUR@@", var.couleur)

  # Pour les exercices d'incident : une page qui contient le marqueur « moulin-panne »
  # arrête Apache 2 min 30 après le démarrage du serveur (une panne simulée).
  panne = strcontains(local.page, "moulin-panne")

  # La taille, avec les noms d'AWS : la mémoire donnée au conteneur.
  tailles  = { "t3.micro" = 128, "t3.small" = 256 }
  memoire  = lookup(local.tailles, var.type_instance, 1024) # tout autre type : un gros serveur
  commande = local.panne ? ["sh", "-c", "trap 'exit 0' TERM; httpd-foreground & sleep 150 & wait $!; httpd -k stop; tail -f /dev/null & wait $!"] : ["httpd-foreground"]
}

resource "docker_container" "serveur" {
  name     = "${var.nom}-${var.couleur}"
  image    = var.image
  hostname = var.couleur
  memory   = local.memoire
  command  = local.commande
  restart  = "unless-stopped"

  # La page de la version. Une nouvelle version = un nouveau conteneur (-/+ dans le plan).
  upload {
    file    = "/usr/local/apache2/htdocs/index.html"
    content = local.contenu
  }

  networks_advanced {
    name = var.reseau # le réseau interne seulement : aucun port ouvert sur l'ordinateur
  }

  lifecycle {
    ignore_changes = [memory_swap] # Docker la calcule lui-même à partir de memory
  }

  dynamic "labels" {
    for_each = merge(var.etiquettes, {
      "moulin.couleur" = var.couleur
      "moulin.version" = var.version_site
    })
    content {
      label = labels.key
      value = labels.value
    }
  }
}

output "nom" {
  value = docker_container.serveur.name
}
