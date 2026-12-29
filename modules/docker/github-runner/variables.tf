variable "location" {
  type = string
}

variable "ipv4_address" {
  type = string
}
variable "tls_dir" {
  type = string
}
variable "vault_host" {
  type = string
}

variable "network_name" {
  type = string
}

variable "repository" {
  type = string
}

variable "state_dir" {
  type = string
}

variable "host_uid" {
  type = number
  validation {
    condition     = var.host_uid > 0 && floor(var.host_uid) == var.host_uid
    error_message = "Use the non-root UID that owns the runner state directory."
  }
}
