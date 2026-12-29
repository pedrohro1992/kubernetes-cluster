output "connection" {
  value = {
    host_dns_port = var.host_dns_port
    host          = docker_container.powerdns.name
    dns_port      = 53
    addresses     = { for name, network in var.networks : name => network.address }
    api_url       = "http://127.0.0.1:8081"
    api_port      = 8081
  }
}
