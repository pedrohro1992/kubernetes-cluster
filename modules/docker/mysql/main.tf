resource "docker_image" "mysql" {
  name         = "mysql:8.4.13"
  keep_locally = true
}

resource "docker_volume" "data" {
  name = var.volume_name

  lifecycle {
    prevent_destroy = true
  }
}

resource "docker_container" "mysql" {
  name    = var.name
  image   = docker_image.mysql.image_id
  restart = "unless-stopped"

  memory             = 512
  memory_swap        = 512
  memory_reservation = 128
  cpus               = "0.5"

  ulimit {
    name = "nofile"
    soft = 65536
    hard = 65536
  }

  # Keep per-connection and instrumentation overhead low on WSL.
  command = [
    "mysqld",
    "--innodb-buffer-pool-size=128M",
    "--max-connections=30",
    "--table-open-cache=400",
    "--performance-schema=OFF",
    "--mysqlx=OFF",
  ]

  env = [
    "MYSQL_DATABASE=${var.database}",
    "MYSQL_USER=${var.username}",
    "MYSQL_ROOT_HOST=localhost",
    "MYSQL_ROOT_PASSWORD_FILE=/run/secrets/root-password",
    "MYSQL_PASSWORD_FILE=/run/secrets/user-password",
  ]

  networks_advanced {
    name = var.network_name
  }

  volumes {
    volume_name    = docker_volume.data.name
    container_path = "/var/lib/mysql"
  }

  dynamic "mounts" {
    for_each = toset(["root-password", "user-password"])
    content {
      type      = "bind"
      source    = "${var.secrets_dir}/${mounts.value}"
      target    = "/run/secrets/${mounts.value}"
      read_only = true
    }
  }

  # TCP skips the temporary socket-only server used during first startup.
  healthcheck {
    test = [
      "CMD-SHELL",
      "MYSQL_PWD=\"$(cat \"$MYSQL_PASSWORD_FILE\")\" mysql --protocol=TCP -h 127.0.0.1 -u \"$MYSQL_USER\" -D \"$MYSQL_DATABASE\" -e 'SELECT 1' >/dev/null",
    ]
    start_period = "60s"
    interval     = "10s"
    timeout      = "5s"
    retries      = 5
  }

  wait         = true
  wait_timeout = 150
}
