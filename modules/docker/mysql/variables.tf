variable "name" {
  type = string
}

variable "volume_name" {
  type = string
}

variable "network_name" {
  type = string
}

variable "database" {
  type = string
}

variable "username" {
  type = string
}

variable "secrets_dir" {
  description = "Absolute path on the Docker host. Only file paths enter Terraform state."
  type        = string
}
