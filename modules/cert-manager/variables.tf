variable "cert_manager_release_name" {
  type        = string
  description = "Name of the helm release"
  default     = "cert-manager"
}

variable "enable_pki_config" {
  type        = bool
  description = "Enable the pki authenticaon on vault"
  default     = false
}

variable "pki_common_name" {
  type        = string
  description = "CN of root to create."
  default     = "internal.infra"
}

variable "cert_manager_role_name" {
  type        = string
  description = "Unique name for the role."
  default     = "internal-dot-infra"
}

variable "vault_issuer_create" {
  type        = bool
  description = "Defines if the vault issuer will be created"
  default     = false
}
