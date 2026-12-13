output "evaluation_irsa_role_arn" {
  description = "Anotação eks.amazonaws.com/role-arn da ServiceAccount do evaluation-service"
  value       = aws_iam_role.irsa["evaluation"].arn
}

output "analytics_irsa_role_arn" {
  description = "Anotação eks.amazonaws.com/role-arn da ServiceAccount do analytics-service"
  value       = aws_iam_role.irsa["analytics"].arn
}

output "service_irsa_role_arns" {
  description = "Role IRSA de cada serviço em service_database_access (anotação eks.amazonaws.com/role-arn da ServiceAccount)"
  value       = { for k, _ in var.service_database_access : k => aws_iam_role.irsa[k].arn }
}

output "service_db_user_arns" {
  description = "ARN rds-db:...:dbuser autorizado para cada serviço"
  value       = local.rds_db_user_arns
}

output "keda_irsa_role_arn" {
  description = "Anotação eks.amazonaws.com/role-arn da ServiceAccount keda-operator (null se create_keda_role = false)"
  value       = try(aws_iam_role.irsa["keda"].arn, null)
}

output "cluster_admin_principal_arns" {
  description = "Principals com Access Entry de admin no cluster"
  value       = keys(aws_eks_access_entry.admin)
}
