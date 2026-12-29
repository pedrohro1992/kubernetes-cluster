terraform {
  required_providers {
    powerdns = {
      source = "pan-net/powerdns"
    }
  }
}

variable "domain" {
  type = string
}

variable "addresses" {
  type = map(string)
}

resource "powerdns_zone" "internal" {
  name        = "${var.domain}."
  kind        = "Native"
  nameservers = ["dns.${var.domain}."]
  lifecycle {
    prevent_destroy = true
  }
}

resource "powerdns_record" "services" {
  for_each = var.addresses
  zone     = powerdns_zone.internal.name
  name     = "${each.key}.${powerdns_zone.internal.name}"
  type     = "A"
  ttl      = 300
  records  = [each.value]
}
