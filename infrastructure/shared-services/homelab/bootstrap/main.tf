terraform {
  required_version = ">= 1.14.4"
  backend "local" {}
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "5.14.0"
    }
  }
}

# Run locally with VAULT_ADDR, VAULT_CACERT and an administrative VAULT_TOKEN.
provider "vault" {}

variable "domain" {
  type    = string
  default = "cacetinho.internal.infra"
}

module "pki" {
  source = "../../../../modules/shared-services/vault-pki"
  domain = var.domain
}

module "kv" {
  source = "../../../../modules/shared-services/vault-kv"
}

output "root_ca" {
  value = module.pki.root_ca
}
