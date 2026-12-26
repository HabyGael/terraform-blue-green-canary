# versions.tf : quel Terraform, quels fournisseurs. Tout tourne sur VOTRE ordinateur, dans Docker : aucun compte infonuagique.

terraform {
  required_version = ">= 1.10.0"

  # L'état est local, un par espace de travail (workspace) : terraform.tfstate.d/prod/ et terraform.tfstate.d/test/.
  # Terraform le verrouille pendant un plan ou un apply : deux commandes en même temps ne peuvent pas l'abîmer.

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.6"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3.4"
    }
  }
}

# Le moteur Docker de votre ordinateur. L'atelier (atelier.cmd ou atelier.sh) lui donne accès : rien à régler.
provider "docker" {}
