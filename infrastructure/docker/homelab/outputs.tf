output "powerdns_admin_url" {
  description = "Local PowerDNS Admin web interface."
  value       = module.powerdns_admin.url
}

output "powerdns" {
  description = "Authoritative DNS addresses and local management API endpoint."
  value       = module.powerdns.connection
}

output "powerdns_mysql" {
  description = "PowerDNS database connection details on the infra network."
  value       = module.powerdns_mysql.connection
}

output "vault" {
  description = "Vault endpoints on the Docker host and the kind network."
  value       = module.vault.connection
}

output "network_config" {
  description = "Docker networks and planned container addresses for the homelab."
  value = {
    domain = var.domain
    networks = {
      for name, network in module.network :
      name => merge(local.networks[name], { id = network.id, name = network.name })
    }
    service_ips     = local.service_ips
    service_aliases = local.service_aliases
  }
}
