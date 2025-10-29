##############################################
# AWS & Cluster Configuration
##############################################
variable "region" {
  description = "AWS region where the cluster is deployed"
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
  default     = "t2s-eks"
}

##############################################
# Namespace Configuration
##############################################
variable "ns_devsecops" {
  description = "Namespace for DevSecOps tools"
  type        = string
  default     = "devsecops"
}

variable "ns_sre" {
  description = "Namespace for SRE/Observability tools"
  type        = string
  default     = "sre"
}

variable "ns_finops" {
  description = "Namespace for FinOps tools"
  type        = string
  default     = "finops"
}

##############################################
# Helm Release Configuration
##############################################
variable "helm_timeout" {
  description = "Timeout (in seconds) for Helm releases"
  type        = number
  default     = 1200
}

variable "helm_wait" {
  description = "Wait for Helm release to complete before marking success"
  type        = bool
  default     = true
}

variable "helm_atomic" {
  description = "Rollback changes on Helm failure"
  type        = bool
  default     = true
}

variable "helm_cleanup_on_fail" {
  description = "Clean up resources on failed Helm releases"
  type        = bool
  default     = true
}

variable "helm_dependency_update" {
  description = "Update Helm chart dependencies before installation"
  type        = bool
  default     = true
}

##############################################
# Grafana Admin Credentials
##############################################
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

##############################################
# Storage & Environment Settings
##############################################
variable "storage_class_name" {
  description = "Default Kubernetes storage class (e.g., gp2, gp3, standard)"
  type        = string
  default     = "gp2"
}

variable "environment" {
  description = "Deployment environment (e.g., dev, stage, prod)"
  type        = string
  default     = "dev"
}

variable "owner" {
  description = "Owner or team responsible for this deployment"
  type        = string
  default     = "t2s"
}

##############################################
# Prometheus Stack Configuration
##############################################
variable "prometheus_release_name" {
  description = "Helm release name for Prometheus"
  type        = string
  default     = "prometheus-stack"
}

variable "prometheus_repo" {
  description = "Helm chart repository for Prometheus stack"
  type        = string
  default     = "https://prometheus-community.github.io/helm-charts"
}

variable "prometheus_chart" {
  description = "Helm chart name for Prometheus stack"
  type        = string
  default     = "kube-prometheus-stack"
}

variable "prometheus_chart_version" {
  description = "Version of the Prometheus Helm chart"
  type        = string
  default     = "61.3.0"
}

variable "alertmanager_enabled" {
  description = "Enable or disable Alertmanager"
  type        = bool
  default     = true
}

variable "prometheus_retention" {
  description = "Prometheus data retention period"
  type        = string
  default     = "15d"
}

variable "prometheus_scrape_interval" {
  description = "Scrape interval for Prometheus metrics collection"
  type        = string
  default     = "30s"
}

variable "prometheus_enable_admin_api" {
  description = "Enable or disable the Prometheus admin API"
  type        = bool
  default     = false
}

##############################################
# Grafana Configuration
##############################################
variable "grafana_enabled" {
  description = "Enable Grafana dashboard as part of Prometheus stack"
  type        = bool
  default     = true
}

variable "grafana_persistence_enabled" {
  description = "Enable persistence for Grafana dashboards"
  type        = bool
  default     = true
}

variable "grafana_persistence_size" {
  description = "Size of Grafana persistent storage"
  type        = string
  default     = "10Gi"
}

##############################################
# Loki Stack Configuration
##############################################
variable "loki_release_name" {
  description = "Helm release name for Loki stack"
  type        = string
  default     = "loki-stack"
}

variable "loki_repo" {
  description = "Helm chart repository for Loki stack"
  type        = string
  default     = "https://grafana.github.io/helm-charts"
}

variable "loki_chart" {
  description = "Helm chart name for Loki stack"
  type        = string
  default     = "loki-stack"
}

variable "loki_chart_version" {
  description = "Version of the Grafana Loki Helm chart to deploy"
  type        = string
  default     = "2.10.2"
}

variable "loki_auth_enabled" {
  description = "Enable authentication for Loki"
  type        = bool
  default     = false
}

variable "loki_is_default" {
  description = "Mark this Loki instance as the default data source"
  type        = bool
  default     = true
}

variable "loki_persistence_enabled" {
  description = "Enable persistence for Loki data storage"
  type        = bool
  default     = true
}

variable "loki_persistence_size" {
  description = "Persistent storage size for Loki logs"
  type        = string
  default     = "20Gi"
}

variable "loki_storage_class" {
  description = "Kubernetes storage class for Loki persistent volume"
  type        = string
  default     = "gp2"
}

variable "loki_port" {
  description = "Loki HTTP port"
  type        = number
  default     = 3100
}

variable "loki_probe_delay" {
  description = "Initial delay for Loki readiness probe"
  type        = number
  default     = 10
}

variable "loki_probe_period" {
  description = "Interval for Loki readiness probe"
  type        = number
  default     = 15
}

variable "loki_grafana_enabled" {
  description = "Enable or disable Grafana deployment inside Loki stack"
  type        = bool
  default     = false
}

##############################################
# Promtail Configuration
##############################################
variable "promtail_enabled" {
  description = "Enable or disable Promtail log shipping in Loki stack"
  type        = bool
  default     = true
}

variable "promtail_extra_volumes" {
  description = "Extra volumes for Promtail (if any)"
  type        = list(any)
  default     = []
}

variable "promtail_extra_volume_mounts" {
  description = "Extra volume mounts for Promtail (if any)"
  type        = list(any)
  default     = []
}
