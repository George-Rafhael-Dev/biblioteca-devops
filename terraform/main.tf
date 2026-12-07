terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {}

# ---------------------------------------------------------
# IMAGEM ÚNICA (Nginx + API + PostgreSQL)
# ---------------------------------------------------------

resource "docker_image" "biblioteca" {
  name = "biblioteca:terraform"

  build {
    context    = "${path.module}/../app"
    dockerfile = "Dockerfile"
  }
}

# ---------------------------------------------------------
# CONTÊINER ÚNICO
# ---------------------------------------------------------

resource "docker_container" "biblioteca" {
  name  = "biblioteca"
  image = docker_image.biblioteca.image_id

  restart = "unless-stopped"

  # DB_HOST/DB_PORT são definidos pelo entrypoint (banco no próprio contêiner)
  env = [
    "JWT_SECRET=${var.jwt_secret}",
    "DB_USER=${var.db_user}",
    "DB_PASSWORD=${var.db_password}",
    "DB_NAME=${var.db_name}"
  ]

  ports {
    internal = 80
    external = 8090
  }

  volumes {
    volume_name    = "biblioteca-pgdata"
    container_path = "/var/lib/postgresql/data"
  }
}
