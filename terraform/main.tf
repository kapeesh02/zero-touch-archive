# Terraform builds the infrastructure: one network, one shared volume, four containers.
# "terraform apply" creates everything, "terraform destroy" removes everything.
# Settings live in variables.tf, printed results live in outputs.tf.

# ---------- Provider ----------
# A provider is the plugin that lets Terraform talk to a platform. Ours talks to Docker.

terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {}

# ---------- Shared pieces ----------

# Containers on this network can reach each other by container name
resource "docker_network" "backup_net" {
  name = "backup-net"
}

# Backup files live here. The dashboard writes to it, Nagios reads from it.
resource "docker_volume" "backups" {
  name = "backups"
}

# ---------- Images ----------

resource "docker_image" "postgres" {
  name         = "postgres:15-alpine"
  keep_locally = true
}

resource "docker_image" "nagios" {
  name         = "jasonrivers/nagios:latest"
  keep_locally = true
}

# Built from our own Dockerfile (Flask + Ansible + postgres tools)
resource "docker_image" "dashboard" {
  name = "backup-dashboard:latest"
  build {
    context    = "${path.module}/.."
    dockerfile = "dashboard/Dockerfile"
  }
}

# ---------- Containers ----------

# 1. The real database, filled with sample data by init.sql
resource "docker_container" "prod" {
  name  = "postgres-prod"
  image = docker_image.postgres.image_id
  env   = ["POSTGRES_PASSWORD=${var.db_password}", "POSTGRES_DB=shop"]

  networks_advanced {
    name = docker_network.backup_net.name
  }

  volumes {
    host_path      = abspath("${path.module}/../db/init.sql")
    container_path = "/docker-entrypoint-initdb.d/init.sql"
    read_only      = true
  }
}

# 2. An empty database, used only to test restores
resource "docker_container" "scratch" {
  name  = "postgres-scratch"
  image = docker_image.postgres.image_id
  env   = ["POSTGRES_PASSWORD=${var.db_password}"]

  networks_advanced {
    name = docker_network.backup_net.name
  }
}

# 3. The dashboard. It also runs the Ansible playbook.
resource "docker_container" "dashboard" {
  name       = "dashboard"
  image      = docker_image.dashboard.image_id
  env        = ["DB_PASSWORD=${var.db_password}", "BACKUP_INTERVAL_MINUTES=${var.backup_interval_minutes}"]
  depends_on = [docker_container.prod, docker_container.scratch]

  ports {
    internal = 5000
    external = 8080
  }

  networks_advanced {
    name = docker_network.backup_net.name
  }

  volumes {
    volume_name    = docker_volume.backups.name
    container_path = "/backups"
  }
}

# 4. Nagios. Read-only access to the backups, plus our config files and our check script.
resource "docker_container" "nagios" {
  name  = "nagios"
  image = docker_image.nagios.image_id
  env   = ["NAGIOSADMIN_USER=nagiosadmin", "NAGIOSADMIN_PASS=nagios"]

  ports {
    internal = 80
    external = 8081
  }

  networks_advanced {
    name = docker_network.backup_net.name
  }

  volumes {
    volume_name    = docker_volume.backups.name
    container_path = "/backups"
    read_only      = true
  }

  # Nagios automatically loads every .cfg file in this folder
  volumes {
    host_path      = abspath("${path.module}/../nagios/conf.d")
    container_path = "/opt/nagios/etc/conf.d"
    read_only      = true
  }

  # The image looks for custom check scripts in this folder
  volumes {
    host_path      = abspath("${path.module}/../nagios/plugins")
    container_path = "/opt/Custom-Nagios-Plugins"
    read_only      = true
  }
}
