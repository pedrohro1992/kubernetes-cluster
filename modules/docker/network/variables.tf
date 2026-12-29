variable "name" {
  type = string
}

variable "cidr" {
  type = string
}

variable "gateway" {
  type = string
}

variable "external" {
  description = "Look up an existing network without managing its lifecycle."
  type        = bool
  default     = false
}
