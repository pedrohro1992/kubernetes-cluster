output "container_id" {
  value = docker_container.mysql.id
}

output "connection" {
  value = {
    host     = docker_container.mysql.name
    port     = 3306
    database = var.database
    username = var.username
  }
}
