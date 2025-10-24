resource "kubernetes_namespace" "devsecops" {
  metadata { name = var.ns_devsecops }
}

resource "helm_release" "kyverno" {
  name       = "kyverno"
  chart      = "kyverno"
  repository = "https://kyverno.github.io/kyverno/"
  version    = "3.1.4"
  namespace  = var.ns_devsecops

  wait     = true
  timeout  = 1200
  values   = [yamlencode({ webhooksTimeoutSeconds = 30 })]

  depends_on = [kubernetes_namespace.devsecops]
}

resource "helm_release" "kyverno_policies" {
  name       = "kyverno-policies"
  chart      = "kyverno-policies"
  repository = "https://kyverno.github.io/kyverno/"
  namespace  = var.ns_devsecops
  wait       = true
  timeout    = 1200

  depends_on = [helm_release.kyverno]
}

resource "helm_release" "trivy_operator" {
  name       = "trivy-operator"
  chart      = "trivy-operator"
  repository = "https://aquasecurity.github.io/helm-charts/"
  namespace  = var.ns_devsecops
  wait       = true
  timeout    = 1200

  values = [yamlencode({
    trivy = {
      ignoreUnfixed = true
      severity      = "HIGH,CRITICAL"
    }
  })]

  depends_on = [helm_release.kyverno_policies]
}

resource "helm_release" "falco" {
  name       = "falco"
  chart      = "falco"
  repository = "https://falcosecurity.github.io/charts"
  namespace  = var.ns_devsecops
  wait       = true
  timeout    = 1200

  depends_on = [helm_release.trivy_operator]
}
