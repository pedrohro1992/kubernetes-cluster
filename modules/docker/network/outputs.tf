output "id" {
  value = var.external ? data.docker_network.existing[0].id : docker_network.this[0].id
}

output "name" {
  value = var.external ? data.docker_network.existing[0].name : docker_network.this[0].name
}
