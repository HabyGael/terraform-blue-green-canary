check "boutique" {
  data "http" "page" {
    url        = "${local.adresse_atelier}/"    # pas localhost
    depends_on = [docker_container.repartiteur] # attendre le répartiteur

    retry {
      attempts     = 5
      min_delay_ms = 2000
      max_delay_ms = 2000
    }
  }

  assert {
    condition     = data.http.page.status_code == 200
    error_message = "La boutique ne répond pas 200 (code reçu : ${data.http.page.status_code})."
  }

  assert {
    condition     = strcontains(data.http.page.response_body, "moulin-ok")
    error_message = "La page ne contient pas le marqueur moulin-ok : ce n'est pas la boutique, ou elle est cassée."
  }
}
