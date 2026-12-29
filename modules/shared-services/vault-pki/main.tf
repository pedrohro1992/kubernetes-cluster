variable "domain" {
  type = string
}

resource "vault_mount" "root" {
  path                  = "pki_root"
  type                  = "pki"
  max_lease_ttl_seconds = 315360000
  lifecycle {
    prevent_destroy = true
  }
}

resource "vault_mount" "intermediate" {
  path                  = "pki"
  type                  = "pki"
  max_lease_ttl_seconds = 157680000
  lifecycle {
    prevent_destroy = true
  }
}

# Vault generates both CA keys internally; Terraform receives only public material.
resource "vault_pki_secret_backend_root_cert" "root" {
  backend     = vault_mount.root.path
  type        = "internal"
  common_name = "${var.domain} Root CA"
  ttl         = 315360000
  lifecycle {
    prevent_destroy = true
  }
}

resource "vault_pki_secret_backend_intermediate_cert_request" "csr" {
  backend     = vault_mount.intermediate.path
  type        = "internal"
  common_name = "${var.domain} Issuing CA"
  lifecycle {
    prevent_destroy = true
  }
}

resource "vault_pki_secret_backend_root_sign_intermediate" "signed" {
  backend         = vault_pki_secret_backend_root_cert.root.backend
  csr             = vault_pki_secret_backend_intermediate_cert_request.csr.csr
  common_name     = "${var.domain} Issuing CA"
  ttl             = 157680000
  max_path_length = 0
  format          = "pem_bundle"
  lifecycle {
    prevent_destroy = true
  }
}

resource "vault_pki_secret_backend_intermediate_set_signed" "issuer" {
  backend     = vault_mount.intermediate.path
  certificate = vault_pki_secret_backend_root_sign_intermediate.signed.certificate
  lifecycle {
    prevent_destroy = true
  }
}

resource "vault_pki_secret_backend_role" "server" {
  for_each = {
    vault              = "vault.${var.domain}"
    internal-dot-infra = var.domain
  }
  backend            = vault_pki_secret_backend_intermediate_set_signed.issuer.backend
  name               = each.key
  allowed_domains    = [each.value]
  allow_bare_domains = true
  allow_subdomains   = each.key != "vault"
  allow_ip_sans      = each.key == "vault"
  allow_localhost    = each.key == "vault"
  server_flag        = true
  client_flag        = false
  ttl                = 2592000
  max_ttl            = 7776000
}

resource "vault_pki_secret_backend_config_urls" "urls" {
  for_each                = toset(["pki_root", "pki"])
  backend                 = each.key
  issuing_certificates    = ["https://vault.${var.domain}:8200/v1/${each.key}/ca"]
  crl_distribution_points = ["https://vault.${var.domain}:8200/v1/${each.key}/crl"]
  depends_on              = [vault_pki_secret_backend_intermediate_set_signed.issuer]
}

output "root_ca" {
  value = vault_pki_secret_backend_root_cert.root.certificate
}
