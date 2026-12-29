variable "network_name" {
  type = string
}

variable "ipv4_address" {
  type = string
}

variable "aliases" {
  type = set(string)
}

variable "api_url" {
  type = string
}

variable "api_key_file" {
  type = string
}

variable "secrets_dir" {
  type = string
}
