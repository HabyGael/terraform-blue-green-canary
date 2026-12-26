output "adresse_boutique" {
  description = "Dans votre navigateur"
  value       = "http://localhost:${var.port_boutique}"
}

output "adresse_test" {
  description = "L'entrée de test, dans votre navigateur : la couleur SANS clients"
  value       = "http://localhost:${var.port_test}"
}

output "partage" {
  value = "blue (${var.version_blue}) : ${100 - var.poids_green} %  ·  green (${var.version_green}) : ${var.poids_green} %  ·  entrée de test : ${local.sans_clients}"
}

output "alarmes" {
  description = "L'état de chaque alarme (inactive, en attente, qui sonne)"
  value       = module.surveillance.alarmes
}

output "courriel" {
  description = "La boîte qui reçoit les alertes"
  value       = module.surveillance.courriel
}


output "tableau_de_bord" {
  description = "Le tableau de bord : vos panneaux, dans la page Graph des mesures (Prometheus)"
  value       = module.surveillance.tableau_de_bord
}
