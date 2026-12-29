terraform {
  required_version = ">= 1.14.4"
  backend "local" {}
  required_providers {
    powerdns = {
      source  = "pan-net/powerdns"
      version = "1.5.0"
    }
  }
}

# Credentials come from the environment, never from saved plan variables.
provider "powerdns" {}

variable "domain" {
  type    = string
  default = "cacetinho.internal.infra"
}

variable "addresses" {
  type = map(string)
  default = {
    vault = "172.18.0.12"
    dns   = "172.18.0.14"
  }
}

variable "gateway_ipv4" {
  description = "Set once the Kubernetes Gateway has a reachable address."
  type        = string
  default     = null
}

module "zone" {
  source    = "../../../modules/shared-services/powerdns-zone"
  domain    = var.domain
  addresses = merge(var.addresses, var.gateway_ipv4 == null ? {} : { "*.apps" = var.gateway_ipv4 })
}
