resource "docker_image" "powerdns" {
  name         = "powerdns/pdns-auth-50:5.0.11"
  keep_locally = true
}

resource "terraform_data" "schema" {
  triggers_replace = [
    var.mysql_container_id,
    docker_image.powerdns.image_id,
    filesha256("${path.module}/scripts/init-schema.sh"),
  ]

  provisioner "local-exec" {
    command = "bash \"${path.module}/scripts/init-schema.sh\""
    environment = {
      DOCKER_HOST     = var.docker_host
      MYSQL_CONTAINER = var.mysql_container_id
      POWERDNS_IMAGE  = docker_image.powerdns.image_id
    }
  }
}

resource "docker_container" "powerdns" {
  name    = "pdns-server"
  image   = docker_image.powerdns.image_id
  restart = "unless-stopped"

  memory             = 128
  memory_swap        = 128
  memory_reservation = 32
  cpus               = "0.25"

  dynamic "networks_advanced" {
    for_each = var.networks
    content {
      name         = networks_advanced.value.name
      ipv4_address = networks_advanced.value.address
      aliases      = var.aliases
    }
  }

  dynamic "ports" {
    for_each = toset(["tcp", "udp"])
    content {
      ip       = "127.0.0.1"
      internal = 53
      external = var.host_dns_port
      protocol = ports.value
    }
  }

  ports {
    ip       = "127.0.0.1"
    internal = 8081
    external = 8081
  }

  upload {
    file = "/etc/powerdns/pdns.conf"
    content = templatefile("${path.module}/templates/pdns.conf.tftpl", {
      mysql      = var.mysql
      allow_from = join(",", concat(["127.0.0.1"], [for network in var.networks : network.gateway], var.api_clients))
    })
  }

  dynamic "mounts" {
    for_each = { api-key = var.api_key_file, mysql-password = var.mysql_password_file }
    content {
      type      = "bind"
      source    = mounts.value
      target    = "/run/secrets/${mounts.key}"
      read_only = true
    }
  }

  # Render secrets in memory as the image's unprivileged pdns user.
  tmpfs      = { "/run/pdns" = "rw,noexec,nosuid,size=1m,uid=953,gid=953,mode=0700" }
  entrypoint = ["/usr/bin/tini", "--", "sh", "-ec"]
  command = [<<-SH
    umask 077
    test -s /run/secrets/api-key
    test -s /run/secrets/mysql-password
    printf 'api-key=%s\ngmysql-password=%s\n' "$(cat /run/secrets/api-key)" "$(cat /run/secrets/mysql-password)" > /run/pdns/secrets.conf
    exec pdns_server --disable-syslog
  SH
  ]

  healthcheck {
    test     = ["CMD", "pdns_control", "rping"]
    interval = "10s"
    timeout  = "5s"
    retries  = 5
  }

  wait         = true
  wait_timeout = 75
  depends_on   = [terraform_data.schema]
}
