# variables.tf : ce qui change d'un environnement à l'autre. Les valeurs sont dans prod.tfvars et test.tfvars.

variable "prenom" {
  description = "Votre prénom, en minuscules, sans accent ni espace"
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9-]{2,14}$", var.prenom))
    error_message = "Le prénom : 2 à 14 caractères, minuscules, chiffres et tirets seulement (ex. melanie)."
  }
}

variable "environnement" {
  description = "test ou prod : il entre dans le nom de chaque ressource, et doit être le nom de l'espace de travail"
  type        = string
  validation {
    condition     = contains(["test", "prod"], var.environnement)
    error_message = "environnement : test ou prod."
  }
}

variable "courriel" {
  description = "L'adresse qui reçoit les alertes (la boîte de courriel de l'environnement les attrape toutes)"
  type        = string
  default     = ""
}
variable "type_instance" {
  description = "La taille des deux serveurs, avec les noms d'AWS (elle fixe la mémoire du conteneur)"
  type        = string
  default     = "t3.micro"


  # Le garde-fou : seulement t3.micro ou t3.small (un bloc validation, comme pour poids_green plus bas).
  # Essayez-le : terraform plan -var-file=prod.tfvars -var="type_instance=m5.large" doit être REFUSÉ.
  validation {
    condition     = contains(["t3.micro", "t3.small"], var.type_instance)
    error_message = "Garde-fou : seulement t3.micro ou t3.small."
  }
}

variable "version_blue" {
  description = "La version du site sur le serveur blue (une page pages/v<version>.html doit exister)"
  type        = string
  default     = "1.0"
}

variable "version_green" {
  description = "La version du site sur le serveur green"
  type        = string
  default     = "1.0"
}

variable "poids_green" {
  description = "La part des visites envoyée à green, de 0 à 100 (le reste va à blue)"
  type        = number
  default     = 0
  validation {
    condition     = var.poids_green >= 0 && var.poids_green <= 100
    error_message = "poids_green : un nombre de 0 à 100."
  }
}

# Les ports de votre ordinateur. Test et production tournent en même temps : chacun ses ports.
variable "port_boutique" {
  description = "Le site : http://localhost:<port>"
  type        = number
}

variable "port_test" {
  description = "L'entrée de test : la couleur SANS clients (blue ou green), pour vérifier avant la bascule : http://localhost:<port>"
  type        = number
}

variable "port_mesures" {
  description = "Les mesures, le tableau de bord et l'état des alarmes : http://localhost:<port>"
  type        = number
  default     = 9090
}

variable "port_courriel" {
  description = "La boîte de courriel qui reçoit les alertes : http://localhost:<port>"
  type        = number
  default     = 8025
}

variable "surveillance" {
  description = "true : les mesures, l'alarme et le courriel tournent dans cet environnement · false : la boutique seulement"
  type        = bool
  default     = true
}

variable "adresse_hote" {
  description = "Le nom de votre ordinateur VU DE L'ATELIER (dans l'atelier, localhost est l'atelier lui-même)"
  type        = string
  default     = "host.docker.internal"
}

variable "revision" {
  description = "La version de la trousse de départ (ne pas modifier)"
  type        = string
  default     = "a"
}
