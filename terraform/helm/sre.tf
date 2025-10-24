resource "kubernetes_namespace" "sre" {
  metadata { name = var.ns_sre }
}

resource "helm_release" "kube_prom_stack" {
  name       = "kube-prom-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  namespace  = var.ns_sre
  wait       = true
  timeout    = 1800

  values = [yamlencode({
    grafana = {
      adminUser     = var.grafana_admin_user
      adminPassword = var.grafana_admin_pass
    }
  })]

  depends_on = [kubernetes_namespace.sre]
}

resource "helm_release" "loki_stack" {
  name       = "loki-stack"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "loki-stack"
  namespace  = var.ns_sre
  wait       = true
  timeout    = 1200

  values = [yamlencode({
    grafana   = { enabled = false }
    promtail  = { enabled = true }
  })]

  depends_on = [helm_release.kube_prom_stack]
}
