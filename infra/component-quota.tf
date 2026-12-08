# Template for a new component. Copy it to infra/component-<name>.tf
# and replace every "quota" with the component name.
#
# Rules that make merges conflict free and order independent:
#   1. One new file per component. Never edit shared files.
#   2. Every name (variables, locals, resources, outputs) starts with the component name.
#   3. Every variable has a default value.
#   4. Use only core values: local.location, local.tags, local.core_name,
#      data.azurerm_resource_group.team, azurerm_kubernetes_cluster.main, random_string.suffix.
#   5. Never reference another component.
#   6. Kubernetes objects go into the component's own namespace.

variable "quota_enabled" {
  description = "Deploy the quota component."
  type        = bool
  default     = true
}

variable "quota_max_pods" {
  description = "Maximum number of pods in the sandbox namespace."
  type        = string
  default     = "10"
}

locals {
  quota_count = var.quota_enabled ? 1 : 0
}

resource "kubernetes_namespace_v1" "quota" {
  count = local.quota_count

  metadata {
    name   = "sandbox"
    labels = { component = "quota", managed_by = "terraform" }
  }
}

resource "kubernetes_resource_quota_v1" "quota" {
  count = local.quota_count

  metadata {
    name      = "sandbox-quota"
    namespace = kubernetes_namespace_v1.quota[0].metadata[0].name
  }

  spec {
    hard = {
      "pods"            = var.quota_max_pods
      "requests.cpu"    = "500m"
      "requests.memory" = "512Mi"
      "limits.cpu"      = "1"
      "limits.memory"   = "1Gi"
    }
  }
}

resource "kubernetes_limit_range_v1" "quota" {
  count = local.quota_count

  metadata {
    name      = "sandbox-defaults"
    namespace = kubernetes_namespace_v1.quota[0].metadata[0].name
  }

  spec {
    limit {
      type = "Container"

      default = {
        cpu    = "100m"
        memory = "128Mi"
      }

      default_request = {
        cpu    = "50m"
        memory = "64Mi"
      }
    }
  }
}

resource "kubernetes_config_map_v1" "quota" {
  count = local.quota_count

  metadata {
    name      = "team-info"
    namespace = kubernetes_namespace_v1.quota[0].metadata[0].name
  }

  data = {
    team    = var.team_name
    purpose = "Sandbox for experiments inside fixed limits"
  }
}

output "quota_namespace" {
  description = "Namespace of the quota component (null when disabled)."
  value       = try(kubernetes_namespace_v1.quota[0].metadata[0].name, null)
}
