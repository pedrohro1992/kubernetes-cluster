locals {
  scheme       = var.tls_dir == null ? "http" : "https"
  host_addr    = "${local.scheme}://127.0.0.1:8200"
  network_addr = "${local.scheme}://${var.ipv4_address}:8200"
}

resource "docker_image" "vault" {
  name         = "hashicorp/vault:2.2.3"
  keep_locally = true
}

resource "docker_volume" "data" {
  name = "vault-data-volume"

  lifecycle {
    prevent_destroy = true
  }
}

resource "docker_container" "vault" {
  name    = "vault"
  image   = docker_image.vault.image_id
  restart = "always"
  command = ["server"]
  env     = concat(["VAULT_ADDR=${local.host_addr}"], var.tls_dir == null ? [] : ["VAULT_CACERT=/vault/ca.pem"])

  dynamic "mounts" {
    for_each = var.tls_dir == null ? {} : { server = "/vault/tls", "ca.pem" = "/vault/ca.pem" }
    content {
      type      = "bind"
      source    = "${var.tls_dir}/${mounts.key}"
      target    = mounts.value
      read_only = true
    }
  }

  dynamic "networks_advanced" {
    for_each = var.tls_dir == null ? [] : [var.ci_network]
    content {
      name         = networks_advanced.value
      ipv4_address = var.ci_address
      aliases      = var.aliases
    }
  }

  memory             = var.memory_mib
  memory_swap        = var.memory_mib # Equal to the RAM limit to disable swap.
  memory_reservation = 128
  cpus               = "0.5"

  capabilities {
    add = ["CAP_IPC_LOCK"]
  }

  ulimit {
    name = "memlock"
    soft = -1
    hard = -1
  }

  networks_advanced {
    name         = var.network_name
    ipv4_address = var.ipv4_address
    aliases      = var.aliases
  }

  ports {
    ip       = "127.0.0.1"
    internal = 8200
    external = 8200
  }

  volumes {
    volume_name    = docker_volume.data.name
    container_path = "/vault/file"
  }

  upload {
    file = "/vault/config/vault.hcl"
    content = templatefile("${path.module}/templates/vault.hcl.tftpl", {
      api_addr = local.network_addr
      tls      = var.tls_dir != null
    })
  }

  # Exit code 2 means the API responds but Vault still needs initialization or unsealing.
  healthcheck {
    test     = ["CMD-SHELL", "vault status >/dev/null || [ $? -eq 2 ]"]
    interval = "10s"
    timeout  = "5s"
    retries  = 3
  }

  wait         = true
  wait_timeout = 60
}
