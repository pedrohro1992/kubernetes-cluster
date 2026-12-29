data "docker_network" "existing" {
  count = var.external ? 1 : 0
  name  = var.name

  lifecycle {
    postcondition {
      condition = self.driver == "bridge" && !self.internal && anytrue([
        for pool in self.ipam_config :
        pool.subnet == var.cidr && pool.gateway == var.gateway
      ])
      error_message = "Network ${var.name} must be a non-internal bridge with subnet ${var.cidr} and gateway ${var.gateway}."
    }
  }
}

resource "docker_network" "this" {
  count  = var.external ? 0 : 1
  name   = var.name
  driver = "bridge"

  ipam_config {
    subnet  = var.cidr
    gateway = var.gateway
    # Reserve the last quarter of the subnet for Docker's dynamic IP allocation.
    ip_range = cidrsubnet(var.cidr, 2, 3)
  }

  lifecycle {
    prevent_destroy = true
  }
}
