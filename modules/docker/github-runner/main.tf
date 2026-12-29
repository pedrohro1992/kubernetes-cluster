resource "docker_image" "runner" {
  name = "homelab/github-runner:2.339.1"
  build {
    context    = abspath("${path.module}/image")
    build_args = { HOST_UID = tostring(var.host_uid) }
  }
  triggers = {
    context = sha256(join("", [for file in fileset("${path.module}/image", "**") : filesha256("${path.module}/image/${file}")]))
  }
}

resource "docker_volume" "registration" {
  name = "github-runner-registration"
  lifecycle {
    prevent_destroy = true
  }
}

resource "docker_container" "runner" {
  name               = "github-runner"
  image              = docker_image.runner.image_id
  restart            = "unless-stopped"
  init               = true
  memory             = 512
  memory_swap        = 512
  memory_reservation = 128
  cpus               = "0.5"
  security_opts      = ["no-new-privileges:true"]

  # Let the listener release its GitHub session before Terraform removes it.
  destroy_grace_seconds = 45

  capabilities {
    drop = ["ALL"]
  }
  env = [
    "VAULT_ADDR=https://${var.vault_host}:8200",
    "VAULT_CACERT=/etc/homelab/ca.pem",
    "ACTIONS_RUNNER_PRINT_LOG_TO_STDOUT=0",
    "RUNNER_REPOSITORY=${var.repository}",
    "HOMELAB_RUNNER_NAME=homelab-${var.location}-01",
    "HOMELAB_RUNNER_LOCATION=${var.location}",
  ]
  networks_advanced {
    name         = var.network_name
    ipv4_address = var.ipv4_address
  }
  dynamic "mounts" {
    for_each = var.tls_dir == null ? [] : [var.tls_dir]
    content {
      type      = "bind"
      source    = "${mounts.value}/ca.pem"
      target    = "/etc/homelab/ca.pem"
      read_only = true
    }
  }
  volumes {
    volume_name    = docker_volume.registration.name
    container_path = "/registration"
  }
  mounts {
    type   = "bind"
    source = var.state_dir
    target = "/states"
  }
  # Registration happens after apply. GitHub's API reports actual online status.
  healthcheck {
    test     = ["CMD-SHELL", "test -f /registration/ready && test -s .credentials && test -w /states && grep -q '^Runner.Listener$' /proc/[0-9]*/comm"]
    interval = "15s"
    timeout  = "5s"
    retries  = 3
  }
}
