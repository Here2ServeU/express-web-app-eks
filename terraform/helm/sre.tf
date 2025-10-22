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
  name       = "loki-stack"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "loki-stack"
  namespace  = var.namespace_sre

  values = [yamlencode({
    promtail = { enabled = true }
    grafana  = { enabled = false }
  })]

  depends_on = [helm_release.prometheus_stack]
}
