resource "vault_mount" "homelab" {
  path = "homelab"
  type = "kv-v2"
  lifecycle {
    prevent_destroy = true
  }
}

resource "vault_policy" "dns" {
  name   = "homelab-dns"
  policy = <<-HCL
    path "${vault_mount.homelab.path}/data/powerdns" {
      capabilities = ["read"]
    }
  HCL
}
