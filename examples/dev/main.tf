provider "aws" {
  region = "us-east-1"
}

# Em uso real, estes valores vêm de module.eks, module.sqs e module.dynamodb no terraform-eks-infra.
variable "oidc_provider_arn" {
  type = string
}

variable "oidc_provider_url" {
  type = string
}

variable "sqs_queue_arn" {
  type = string
}

variable "dynamodb_table_arn" {
  type = string
}

module "iam" {
  source = "../.."

  name_prefix        = "togglemaster-dev"
  oidc_provider_arn  = var.oidc_provider_arn
  oidc_provider_url  = var.oidc_provider_url
  sqs_queue_arn      = var.sqs_queue_arn
  dynamodb_table_arn = var.dynamodb_table_arn

  # Login no banco por token IAM: uma role por serviço, só no banco e no usuário dele.
  service_database_access = {
    auth = {
      namespace       = "auth"
      service_account = "auth-service"
      db_resource_id  = "db-EXEMPLO"
      db_user         = "auth_app"
    }
  }

  tags = {
    Project     = "togglemaster"
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}

output "analytics_irsa_role_arn" {
  value = module.iam.analytics_irsa_role_arn
}
