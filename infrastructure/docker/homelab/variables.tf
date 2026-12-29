variable "vault_memory_mib" {
  type    = number
  default = 512
}

variable "runner_location" {
  type    = string
  default = "wsl"
  validation {
    condition     = contains(["aws", "wsl"], var.runner_location)
    error_message = "Choose aws or wsl."
  }
}

variable "vault_tls_enabled" {
  description = "Disable only for first-time bootstrap before issuing the Vault certificate."
  type        = bool
  default     = true
}

variable "runner_repository" {
  description = "Private GitHub repository authorized to use this runner."
  type        = string
  default     = "pedrohro1992/homelab-deployments"
}

variable "runner_host_uid" {
  description = "UID of the local state owner (id -u)."
  type        = number
  default     = 1000
}

variable "powerdns_admin_secrets_dir" {
  description = "Private directory containing the PowerDNS Admin signing key and bcrypt salt."
  type        = string
  default     = "~/.config/homelab/powerdns-admin"
}

variable "powerdns_host_port" {
  description = "DNS port published on localhost. WSL may intercept port 53."
  type        = number
  default     = 1053

  validation {
    condition     = var.powerdns_host_port >= 1 && var.powerdns_host_port <= 65535 && floor(var.powerdns_host_port) == var.powerdns_host_port
    error_message = "Choose an integer DNS port between 1 and 65535."
  }
}

variable "powerdns_api_key_file" {
  description = "Path to the PowerDNS API key on the Docker host."
  type        = string
  default     = "~/.config/homelab/powerdns/api-key"
}

variable "mysql_secrets_dir" {
  description = "Directory on the Docker host containing the PowerDNS MySQL password files."
  type        = string
  default     = "~/.config/homelab/pdns-mysql"
}

variable "docker_host" {
  description = "Docker daemon endpoint."
  type        = string
  default     = "unix:///var/run/docker.sock"
}

variable "domain" {
  description = "Internal DNS zone without a trailing dot."
  type        = string
  default     = "cacetinho.internal.infra"

  validation {
    condition = length(var.domain) <= 253 && alltrue([
      for label in split(".", var.domain) : can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", label))
    ])
    error_message = "Use a valid lowercase DNS domain without a trailing dot."
  }
}

variable "storage_root" {
  description = "Base directory for persistent bind mounts on the Docker host."
  type        = string
  default     = "/data/docker"

  validation {
    condition     = startswith(var.storage_root, "/") && !endswith(var.storage_root, "/") && !contains(split("/", var.storage_root), "..")
    error_message = "Provide an absolute path without '..' or a trailing slash."
  }
}

variable "kind_network_external" {
  description = "Use the existing kind network. Set to false to create it on a fresh Docker host."
  type        = bool
  default     = true
}

variable "network_cidrs" {
  description = "IPv4 subnets for shared Docker networks."
  type = object({
    kind  = string
    infra = string
    ci    = optional(string, "172.20.0.0/16")
  })
  default = {
    kind  = "172.18.0.0/16"
    infra = "172.19.0.0/16"
  }

  validation {
    condition = try(alltrue([
      for cidr in values(var.network_cidrs) :
      cidrnetmask(cidr) != "" && cidrhost(cidr, 0) == split("/", cidr)[0] && cidrhost(cidr, 23) != ""
    ]), false)
    error_message = "Use IPv4 network addresses in CIDR notation with room for reserved IPs (prefix length at most 27)."
  }

  validation {
    condition = try(alltrue([
      for pair in setproduct(keys(var.network_cidrs), keys(var.network_cidrs)) :
      cidrhost("${split("/", var.network_cidrs[pair[0]])[0]}/${split("/", var.network_cidrs[pair[1]])[1]}", 0) != cidrhost(var.network_cidrs[pair[1]], 0)
      if pair[0] != pair[1]
    ]), false)
    error_message = "Docker subnets must not overlap."
  }
}
