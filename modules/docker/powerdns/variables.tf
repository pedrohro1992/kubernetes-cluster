variable "api_clients" {
  type    = list(string)
  default = []
}

variable "host_dns_port" {
  type = number
}

variable "docker_host" {
  type = string
}

variable "mysql" {
  type = object({
    host     = string
    port     = number
    database = string
    username = string
  })
}

variable "mysql_container_id" {
  type = string
}

variable "mysql_password_file" {
  type = string
}

variable "api_key_file" {
  type = string
}

variable "networks" {
  type = map(object({
    name    = string
    address = string
    gateway = string
  }))
}

variable "aliases" {
  type = set(string)
}
