terraform {
  backend "local" {
    path = "terraform.tfstate"
  }
}

module "network" {
  source   = "../../../modules/docker/network"
  for_each = local.networks

  name     = each.key
  cidr     = each.value.cidr
  gateway  = each.value.gateway
  external = each.key == "kind" && var.kind_network_external
}

module "vault" {
  source = "../../../modules/docker/vault"

  network_name = module.network["kind"].name
  ipv4_address = local.service_ips.vault.kind
  aliases      = local.service_aliases.vault
  tls_dir      = local.tls_dir
  ci_network   = module.network["ci"].name
  ci_address   = local.service_ips.vault.ci
  memory_mib   = var.vault_memory_mib
}

module "github_runner" {
  source = "../../../modules/docker/github-runner"

  network_name = module.network["ci"].name
  repository   = var.runner_repository
  location     = var.runner_location
  host_uid     = var.runner_host_uid
  state_dir    = pathexpand("~/.local/share/homelab/states/runner")
  ipv4_address = local.service_ips.github-runner.ci
  tls_dir      = local.tls_dir
  vault_host   = "vault.${var.domain}"
}

module "powerdns_mysql" {
  source = "../../../modules/docker/mysql"

  name         = "pdns-server-mysql"
  volume_name  = "pdns-mysql-volume"
  network_name = module.network["infra"].name
  database     = "powerdns"
  username     = "powerdns-svc-user"
  secrets_dir  = pathexpand(var.mysql_secrets_dir)
}

module "powerdns" {
  source = "../../../modules/docker/powerdns"

  docker_host         = var.docker_host
  mysql               = module.powerdns_mysql.connection
  mysql_container_id  = module.powerdns_mysql.container_id
  mysql_password_file = "${pathexpand(var.mysql_secrets_dir)}/user-password"
  api_key_file        = pathexpand(var.powerdns_api_key_file)
  host_dns_port       = var.powerdns_host_port
  api_clients         = [local.service_ips.powerdns-admin.infra, local.service_ips.github-runner.ci]
  aliases             = local.service_aliases.powerdns
  networks = {
    for name, address in local.service_ips.powerdns : name => {
      name    = module.network[name].name
      address = address
      gateway = local.networks[name].gateway
    }
  }
}

module "powerdns_admin" {
  source = "../../../modules/docker/powerdns-admin"

  network_name = module.network["infra"].name
  ipv4_address = local.service_ips.powerdns-admin.infra
  aliases      = local.service_aliases.powerdns-admin
  api_url      = "http://${module.powerdns.connection.host}:${module.powerdns.connection.api_port}"
  api_key_file = pathexpand(var.powerdns_api_key_file)
  secrets_dir  = pathexpand(var.powerdns_admin_secrets_dir)
}
