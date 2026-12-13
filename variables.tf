variable "name_prefix" {
  description = "Prefixo das roles (ex.: togglemaster-dev)"
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN do provedor OIDC do cluster (output do terraform-eks-cluster)"
  type        = string
}

variable "oidc_provider_url" {
  description = "URL do provedor OIDC, sem https:// (output do terraform-eks-cluster)"
  type        = string
}

variable "evaluation_namespace" {
  description = "Namespace Kubernetes do evaluation-service"
  type        = string
  default     = "evaluation"
}

variable "analytics_namespace" {
  description = "Namespace Kubernetes do analytics-service"
  type        = string
  default     = "analytics"
}

variable "evaluation_service_account" {
  description = "ServiceAccount do evaluation-service"
  type        = string
  default     = "evaluation-service"
}

variable "analytics_service_account" {
  description = "ServiceAccount do analytics-service"
  type        = string
  default     = "analytics-service"
}

variable "sqs_queue_arn" {
  description = "ARN da fila de eventos"
  type        = string
}

variable "dynamodb_table_arn" {
  description = "ARN da tabela de analytics"
  type        = string
}

variable "create_keda_role" {
  description = "Cria a role IRSA do operador do KEDA (lê a profundidade da fila SQS)"
  type        = bool
  default     = true
}

variable "keda_namespace" {
  description = "Namespace do KEDA"
  type        = string
  default     = "keda"
}

variable "keda_service_account" {
  description = "ServiceAccount do operador do KEDA"
  type        = string
  default     = "keda-operator"
}

variable "service_database_access" {
  description = <<-EOT
    Serviços que entram no PostgreSQL (RDS) com token IAM. Chave = nome do serviço (a role vira
    <name_prefix>-<chave>-service). db_resource_id vem do output resource_ids do módulo RDS e
    db_user é o usuário do banco com GRANT rds_iam.
  EOT
  type = map(object({
    namespace       = string
    service_account = string
    db_resource_id  = string
    db_user         = string
  }))
  default = {}
}

variable "elasticache_connect_arns" {
  description = "ARNs do grupo de replicação e do usuário IAM do ElastiCache que o evaluation-service pode usar (elasticache:Connect). Vazio não concede nada"
  type        = list(string)
  default     = []
}

variable "cluster_name" {
  description = "Nome do cluster, para as Access Entries (null não cria nenhuma)"
  type        = string
  default     = null
}

variable "cluster_admin_principal_arns" {
  description = "ARNs de usuários/roles IAM existentes que recebem acesso admin ao cluster (exige authentication_mode API ou API_AND_CONFIG_MAP)"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags aplicadas a todos os recursos"
  type        = map(string)
  default     = {}
}
