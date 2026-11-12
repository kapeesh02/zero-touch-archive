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
