variable "namespace_devsecops" {
  description = "Namespace for DevSecOps tools"
  type        = string
  default     = "devsecops"
}

variable "namespace_sre" {
  description = "Namespace for SRE tools"
  type        = string
  default     = "sre"
}

variable "namespace_finops" {
  description = "Namespace for FinOps tools"
  type        = string
  default     = "finops"
}

variable "grafana_admin_user" {
  description = "Grafana admin username"
  type        = string
  default     = "admin"
}

variable "grafana_admin_password" {
  description = "Grafana admin password"
  type        = string
  default     = "admin123"
}

variable "kubecost_cluster_name" {
  description = "Cluster name for Kubecost dashboard"
  type        = string
  default     = "t2s-eks"
}
