variable "web_enabled" {
  description = "Enable the web component."
  type        = bool
  default     = false
}

variable "web_replicas" {
  description = "Number of web replicas."
  type        = number
  default     = 1
}

variable "web_image" {
  description = "Web container image."
  type        = string
  default     = "mcr.microsoft.com/azuredocs/aks-helloworld:v1"
}

locals {
  web_count = var.web_enabled ? 1 : 0
}

resource "kubernetes_namespace_v1" "web" {
  count = local.web_count

  metadata {
    name = "web"

    labels = {
      component  = "web"
      managed_by = "terraform"
    }
  }
}

resource "kubernetes_deployment_v1" "web" {
  count = local.web_count

  metadata {
    name      = "web"
    namespace = kubernetes_namespace_v1.web[0].metadata[0].name

    labels = {
      app       = "web"
      component = "web"
    }
  }

  spec {
    replicas = var.web_replicas

    selector {
      match_labels = {
        app       = "web"
        component = "web"
      }
    }

    template {
      metadata {
        labels = {
          app       = "web"
          component = "web"
        }
      }

      spec {
        container {
          name  = "web"
          image = var.web_image

          port {
            container_port = 80
          }

          env {
            name  = "TITLE"
            value = "DevOps course capstone: ${var.team_name}"
          }

          resources {
            requests = {
              cpu    = "50m"
              memory = "64Mi"
            }

            limits = {
              cpu    = "250m"
              memory = "128Mi"
            }
          }
        }
      }
    }
  }
}

resource "kubernetes_service_v1" "web" {
  count = local.web_count

  metadata {
    name      = "web"
    namespace = kubernetes_namespace_v1.web[0].metadata[0].name
  }

  spec {
    selector = {
      app       = "web"
      component = "web"
    }

    port {
      port        = 80
      target_port = 80
    }

    type = "LoadBalancer"
  }
}

output "web_url" {
  description = "Public URL of the web application."
  value       = try("http://${kubernetes_service_v1.web[0].status[0].load_balancer[0].ingress[0].ip}", null)
}


