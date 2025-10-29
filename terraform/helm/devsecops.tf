##############################################
# Namespace for DevSecOps Tools
##############################################
resource "kubernetes_namespace" "devsecops" {
  metadata {
    name = var.ns_devsecops
  }
}

##############################################
# Kyverno (Policy Engine — Hook-Free)
##############################################
resource "helm_release" "kyverno" {
  name             = "kyverno"
  repository       = "https://kyverno.github.io/kyverno/"
  chart            = "kyverno"
  version          = "3.1.4"
  namespace        = var.ns_devsecops
  create_namespace = false

  # ✅ Disable Helm waiting and hooks entirely
  wait              = false
  timeout           = 120
  atomic            = false
  cleanup_on_fail   = true
  dependency_update = true
  disable_webhooks  = true

  # ✅ Disable hooks and CRD upgrades that trigger timeouts
  skip_crds = true

  values = [yamlencode({
    admissionController = {
      replicas      = 1
      failurePolicy = "Ignore"
    }
    cleanupJob             = { create = false }
    postUpgrade            = { enabled = false }
    postUpgradeHook        = { enabled = false }
    preDelete              = { enabled = false }
    metricsConfig          = { enabled = false }
    tracing                = { enabled = false }
    webhooksTimeoutSeconds = 10
  })]

  depends_on = [kubernetes_namespace.devsecops]
}

##############################################
# Kyverno Policies
##############################################
resource "helm_release" "kyverno_policies" {
  name       = "kyverno-policies"
  repository = "https://kyverno.github.io/kyverno/"
  chart      = "kyverno-policies"
  version    = "3.1.4"
  namespace  = var.ns_devsecops

  wait              = false
  timeout           = 120
  atomic            = false
  cleanup_on_fail   = true
  dependency_update = true

  depends_on = [helm_release.kyverno]
}

##############################################
# Trivy & Falco
##############################################
resource "helm_release" "trivy_operator" {
  name       = "trivy-operator"
  repository = "https://aquasecurity.github.io/helm-charts/"
  chart      = "trivy-operator"
  namespace  = var.ns_devsecops
  wait       = false
  timeout    = 120
  atomic     = false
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
  namespace  = var.ns_devsecops
  wait       = false
  timeout    = 120
  atomic     = false
  values = [yamlencode({
    falco = { jsonOutput = true }
  })]
  depends_on = [helm_release.trivy_operator]
}
