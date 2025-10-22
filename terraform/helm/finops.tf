resource "kubernetes_namespace" "finops" {
  metadata {
    name = var.namespace_finops
  }
}

resource "helm_release" "kubecost" {
  name       = "kubecost"
  repository = "https://kubecost.github.io/cost-analyzer/"
  chart      = "cost-analyzer"
  namespace  = var.namespace_finops

  values = [yamlencode({
    kubecostProductConfigs = {
      clusterName = var.kubecost_cluster_name
    }
    persistentVolume = { enabled = false }
  })]
}
