##############################################
# Namespace for SRE Tools
##############################################
resource "kubernetes_namespace" "sre" {
  metadata { name = var.ns_sre }
}

##############################################
# Prometheus Stack
##############################################
resource "helm_release" "prometheus_stack" {
  name             = "prometheus-stack"
  namespace        = var.ns_sre
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = "61.3.0"
  create_namespace = true

  values = [yamlencode({
    grafana = {
      enabled       = false
      adminUser     = var.grafana_admin_user
      adminPassword = var.grafana_admin_password
    }
    prometheusOperator = {
      admissionWebhooks = {
        enabled = true
        patch = {
          enabled = true
          podAnnotations = {
            "admission.kyverno.io/ignore" = "true"
          }
        }
      }
    }
  })]

  wait              = var.helm_wait
  timeout           = var.helm_timeout
  atomic            = false
  cleanup_on_fail   = var.helm_cleanup_on_fail
  dependency_update = true
  depends_on        = [kubernetes_namespace.sre]
}

##############################################
# Loki (Strict SingleBinary Mode — validated)
##############################################
##############################################
# Loki (SingleBinary Local Mode with Test Schema)
##############################################
resource "helm_release" "loki" {
  name             = "loki"
  namespace        = var.ns_sre
  repository       = "https://grafana.github.io/helm-charts"
  chart            = "loki"
  version          = "6.7.0"
  create_namespace = false

  values = [yamlencode({
    deploymentMode = "SingleBinary"

    singleBinary = {
      replicas = 1
      persistence = {
        enabled          = true
        size             = var.loki_persistence_size
        accessModes      = ["ReadWriteOnce"]
        storageClassName = var.loki_storage_class
      }
    }

    # Disable distributed & scalable components
    simpleScalable = { enabled = false, replicas = 0 }
    backend        = { enabled = false, replicas = 0 }
    read           = { enabled = false, replicas = 0 }
    write          = { enabled = false, replicas = 0 }

    # ✅ Key Fix: enable Loki's built-in test schema
    loki = {
      useTestSchema = true
      storage       = { type = "filesystem" }

      commonConfig = { replication_factor = 1 }

      storage_config = {
        boltdb_shipper = {
          active_index_directory = "/var/loki/index"
          cache_location         = "/var/loki/cache"
          shared_store           = "filesystem"
        }
        filesystem = { directory = "/var/loki/chunks" }
      }

      compactor = {
        shared_store      = "filesystem"
        working_directory = "/var/loki/compactor"
      }

      limits_config = {
        reject_old_samples         = true
        reject_old_samples_max_age = "168h"
      }

      ingester = {
        wal = {
          enabled = true
          dir     = "/var/loki/wal"
        }
      }
    }
  })]

  wait              = false
  timeout           = 300
  atomic            = false
  cleanup_on_fail   = true
  dependency_update = true

  depends_on = [helm_release.prometheus_stack]
}


##############################################
# Promtail
##############################################
resource "helm_release" "promtail" {
  name             = "promtail"
  namespace        = var.ns_sre
  repository       = "https://grafana.github.io/helm-charts"
  chart            = "promtail"
  version          = "6.15.5"
  create_namespace = false

  values = [yamlencode({
    config = {
      clients = [{ url = "http://loki:3100/loki/api/v1/push" }]
    }
  })]

  timeout           = 300
  wait              = false
  atomic            = false
  cleanup_on_fail   = true
  dependency_update = true
  depends_on        = [helm_release.loki]
}
