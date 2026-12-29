variable "memory_mib" {
  type    = number
  default = 512
  validation {
    condition     = var.memory_mib >= 512 && floor(var.memory_mib) == var.memory_mib
    error_message = "Use an integer memory limit of at least 512 MiB."
  }
}

variable "tls_dir" {
  type = string
}
variable "ci_network" {
  type = string
}
variable "ci_address" {
  type = string
}

variable "network_name" {
  type = string
}

variable "ipv4_address" {
  type = string
}

variable "aliases" {
  type = set(string)
}
