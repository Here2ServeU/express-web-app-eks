resource "kubernetes_namespace" "finops" {
  metadata { name = var.ns_finops }
}

resource "helm_release" "kubecost" {
  name       = "kubecost"
  repository = "https://kubecost.github.io/cost-analyzer/"
  chart      = "cost-analyzer"
  namespace  = var.ns_finops
  wait       = true
  timeout    = 1800

  # start simple; add your own values file later
  values = [yamlencode({
    kubecostToken = "demo"
  })]

  depends_on = [kubernetes_namespace.finops]
}
