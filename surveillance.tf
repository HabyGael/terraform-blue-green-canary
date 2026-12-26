# surveillance.tf : qui est prévenu, de quoi, et où on regarde.
# Les conteneurs de surveillance sont dans modules/observabilite (complet). Ici : VOS choix.
# En test, surveillance = false (dans test.tfvars) : aucun conteneur de surveillance, la boutique seulement.

locals {

  # « Serveurs en bonne santé » = combien de serveurs (blue, green) répondent aux sondes du répartiteur : 0, 1 ou 2.
  # L'alarme sonne quand ce nombre reste SOUS le seuil pendant toute la durée.
  #   - Le seuil : avec 1, l'alarme sonne-t-elle si green tombe pendant un canari ? Et avec 2 ?  (0 : elle ne sonne jamais)
  #   - La durée : trop courte (« 5s »), elle réveille la personne de garde pour rien ; trop longue, elle dépasse le besoin B5
  #     (être prévenu en moins de 5 minutes). Format : « 30s », « 1m », « 2m »…
  alarme_seuil = 2
  alarme_duree = "1m"
}

module "surveillance" {
  source         = "./modules/observabilite"
  active         = var.surveillance
  nom            = local.nom
  etiquettes     = local.etiquettes
  images         = { for k, v in docker_image.image : k => v.image_id }
  reseau_public  = docker_network.public.name
  reseau_interne = docker_network.interne.name
  repartiteur    = docker_container.repartiteur.name
  port_mesures   = var.port_mesures
  port_courriel  = var.port_courriel

  # Le canal d'alerte : l'adresse qui reçoit les courriels ALARME et RÉSOLUE (voir la boîte : terraform output courriel)
  courriel = var.courriel


  conservation_mesures_jours = 14


  # Vérifiez ensuite : terraform output alarmes (la page des alarmes : elle doit être là, verte « inactive »).
  alarmes = [
    {
      nom         = "${local.nom}-serveur-malade"
      expression  = "sum(traefik_service_server_up{service=~\"blue@file|green@file\"}) < ${local.alarme_seuil}"
      duree       = local.alarme_duree
      description = "Moins de ${local.alarme_seuil} serveur(s) en bonne santé depuis ${local.alarme_duree}"
    },
  ]


  panneaux = [
    {
      titre   = "Visites par minute, par couleur"
      requete = "sum by (service) (rate(traefik_service_requests_total{service=~\"blue@file|green@file\"}[1m])) * 60"
    },
    {
      titre   = "Erreurs par minute (4xx et 5xx), par code"
      requete = "sum by (code) (rate(traefik_entrypoint_requests_total{entrypoint=\"web\", code=~\"[45]..\"}[1m])) * 60"
    },
    {
      titre   = "Serveurs en bonne santé (1 = oui, 0 = non)"
      requete = "max by (service) (traefik_service_server_up{service=~\"blue@file|green@file\"})"
    },
  ]
}
