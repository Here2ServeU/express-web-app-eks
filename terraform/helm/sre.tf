resource "kubernetes_namespace" "sre" {
  metadata {
    name = var.namespace_sre
  }
}

resource "helm_release" "prometheus_stack" {
  name       = "kube-prom-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  namespace  = var.namespace_sre

  values = [yamlencode({
    grafana = {
      adminUser     = var.grafana_admin_user
      adminPassword = var.grafana_admin_password
    }
  })]
}

resource "helm_release" "loki_stack" {
  name             = "loki-stack"
  namespace        = "sre"
  repository       = "https://grafana.github.io/helm-charts"
  chart            = "loki-stack"
  version          = "2.10.0"
  create_namespace = true

  timeout          = 1200
  wait             = true
  atomic           = false
  cleanup_on_fail  = true
  dependency_update = true

  set {
    name  = "grafana.enabled"
    value = false
  }

  set {
    name  = "promtail.enabled"
    value = true
  }

  depends_on = [kubernetes_namespace.sre]
}
