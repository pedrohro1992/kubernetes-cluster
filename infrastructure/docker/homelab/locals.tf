locals {
  tls_dir = var.vault_tls_enabled ? pathexpand("~/.config/homelab/vault-tls") : null
  # Use the first host address as the gateway for each network.
  networks = {
    for network_name, network_cidr in var.network_cidrs :
    network_name => {
      cidr    = network_cidr
      gateway = cidrhost(network_cidr, 1)
    }
  }

  # Keep the static host numbers from the original Compose files.
  service_ips = {
    vault = {
      kind = cidrhost(var.network_cidrs.kind, 12)
      ci   = cidrhost(var.network_cidrs.ci, 12)
    }
    powerdns = {
      kind  = cidrhost(var.network_cidrs.kind, 14)
      infra = cidrhost(var.network_cidrs.infra, 22)
      ci    = cidrhost(var.network_cidrs.ci, 14)
    }
    powerdns-admin = {
      infra = cidrhost(var.network_cidrs.infra, 23)
    }
    github-runner = {
      ci = cidrhost(var.network_cidrs.ci, 10)
    }
  }

  # Generate short and fully qualified Docker DNS aliases.
  service_aliases = {
    for service_name in keys(local.service_ips) :
    service_name => [
      service_name,
      "${service_name}.${var.domain}"
    ]
  }
}
