output "url" {
  value = "http://127.0.0.1:${one(docker_container.admin.ports).external}"
}
