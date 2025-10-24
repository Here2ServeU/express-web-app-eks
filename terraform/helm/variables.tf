variable "region"            { type = string }
variable "cluster_name"      { type = string }
variable "ns_devsecops"      { type = string  default = "devsecops" }
variable "ns_sre"            { type = string  default = "sre" }
variable "ns_finops"         { type = string  default = "finops" }
variable "grafana_admin_user"{ type = string  default = "admin" }
variable "grafana_admin_pass"{ type = string  default = "admin123" }
