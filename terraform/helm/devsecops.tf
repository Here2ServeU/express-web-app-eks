resource "kubernetes_namespace" "devsecops" {
  metadata {
    name = var.namespace_devsecops
  }
}

resource "helm_release" "kyverno" {
  name       = "kyverno"
  repository = "https://kyverno.github.io/kyverno/"
  chart      = "kyverno"
  namespace  = var.namespace_devsecops
  timeout          = 900   # 15 minutes
  wait             = true
  recreate_pods    = true
  force_update     = true
  cleanup_on_fail  = true
}

resource "helm_release" "kyverno_policies" {
  name       = "kyverno-policies"
  repository = "https://kyverno.github.io/kyverno/"
  chart      = "kyverno-policies"
  namespace  = var.namespace_devsecops
  depends_on = [helm_release.kyverno]
}

resource "helm_release" "trivy_operator" {
  name       = "trivy-operator"
  repository = "https://aquasecurity.github.io/helm-charts/"
  chart      = "trivy-operator"
  namespace  = var.namespace_devsecops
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
  repository = "https://falcosecurity.github.io/charts"
  chart      = "falco"
  namespace  = var.namespace_devsecops
  values = [yamlencode({
    falco = { jsonOutput = true }
  })]
  depends_on = [helm_release.trivy_operator]
}
