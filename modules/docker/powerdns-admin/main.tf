resource "docker_image" "admin" {
  name         = "powerdnsadmin/pda-legacy:2026.11.3"
  keep_locally = true
}

resource "docker_volume" "data" {
  name = "pda-data"

  lifecycle {
    prevent_destroy = true
  }
}

resource "docker_container" "admin" {
  name    = "pdns-admin"
  image   = docker_image.admin.image_id
  restart = "unless-stopped"

  memory             = 256
  memory_swap        = 256
  memory_reservation = 64
  cpus               = "0.25"

  networks_advanced {
    name         = var.network_name
    ipv4_address = var.ipv4_address
    aliases      = var.aliases
  }

  ports {
    ip       = "127.0.0.1"
    internal = 80
    external = 9191
  }

  volumes {
    volume_name    = docker_volume.data.name
    container_path = "/data"
  }

  dynamic "mounts" {
    for_each = {
      api-key    = var.api_key_file
      secret-key = "${var.secrets_dir}/secret-key"
      salt       = "${var.secrets_dir}/salt"
    }
    content {
      type      = "bind"
      source    = mounts.value
      target    = "/run/secrets/${mounts.key}"
      read_only = true
    }
  }

  env = [
    "GUNICORN_WORKERS=1",
    "SQLALCHEMY_DATABASE_URI=sqlite:////data/pda.sqlite",
    "PDNS_API_URL=${var.api_url}",
    "PDNS_API_KEY_FILE=/run/secrets/api-key",
    "SECRET_KEY_FILE=/run/secrets/secret-key",
    "SALT_FILE=/run/secrets/salt",
    "SIGNUP_ENABLED=false",
  ]

  healthcheck {
    test         = ["CMD", "curl", "-fsS", "-o", "/dev/null", "http://127.0.0.1/login"]
    start_period = "60s"
    interval     = "15s"
    timeout      = "5s"
    retries      = 4
  }

  wait         = true
  wait_timeout = 150
}
