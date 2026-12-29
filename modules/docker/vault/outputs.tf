output "connection" {
  value = {
    container    = docker_container.vault.name
    host_addr    = local.host_addr
    network_addr = local.network_addr
  }
}
