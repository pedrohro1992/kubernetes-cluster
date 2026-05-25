resource "vault_mount" "pki" {
  count                 = var.enable_pki_config ? 1 : 0
  path                  = "pki"
  type                  = "pki"
  max_lease_ttl_seconds = 315360000
}

resource "vault_pki_secret_backend_root_cert" "cert_manager_root" {
  count = var.enable_pki_config ? 1 : 0

  backend     = vault_mount.pki[0].path
  type        = "internal"
  common_name = var.pki_common_name
}

resource "vault_pki_secret_backend_config_urls" "cert_manager_urls" {
  count = var.enable_pki_config ? 1 : 0

  backend = vault_mount.pki[0].path

  issuing_certificates    = ["http://vault.vault.svc:8200/v1/pki/ca"]
  crl_distribution_points = ["http://vault.vault.svc:8200/v1/pki/crl"]
}

resource "vault_pki_secret_backend_role" "cert_manager_role" {
  count = var.enable_pki_config ? 1 : 0

  backend          = vault_mount.pki[0].path
  name             = var.cert_manager_role_name
  allowed_domains  = [var.pki_common_name]
  allow_subdomains = true
  max_ttl          = "72"
}
