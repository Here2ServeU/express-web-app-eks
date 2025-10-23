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

resource "helm_release" "kyverno" {
  name             = "kyverno"
  namespace        = "devsecops"
  repository       = "https://kyverno.github.io/kyverno/"
  chart            = "kyverno"
  create_namespace = true
  version          = "3.1.4"

  timeout          = 1200   # 20 minutes
  wait             = true
  atomic           = false
  cleanup_on_fail  = true
  dependency_update = true

  set {
    name  = "webhooksTimeoutSeconds"
    value = 30
  }

  depends_on = [kubernetes_namespace.devsecops]
}

resource "helm_release" "kyverno" {
  name             = "kyverno"
  namespace        = "devsecops"
  repository       = "https://kyverno.github.io/kyverno/"
  chart            = "kyverno"
  create_namespace = true
  version          = "3.1.4"

  timeout          = 1200   # 20 minutes
  wait             = true
  atomic           = false
  cleanup_on_fail  = true
  dependency_update = true

  set {
    name  = "webhooksTimeoutSeconds"
    value = 30
  }

  depends_on = [kubernetes_namespace.devsecops]
}
