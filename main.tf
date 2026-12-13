data "aws_region" "current" {}

data "aws_caller_identity" "current" {}

locals {
  # arn:aws:rds-db:<região>:<conta>:dbuser:<resource_id>/<usuário>: o que o rds-db:connect exige.
  rds_db_user_arns = {
    for k, v in var.service_database_access : k => "arn:aws:rds-db:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:dbuser:${v.db_resource_id}/${v.db_user}"
  }

  database_irsa = {
    for k, v in var.service_database_access : k => {
      role_name       = "${var.name_prefix}-${k}-service"
      namespace       = v.namespace
      service_account = v.service_account
      statements = [{
        sid       = "ConnectToDatabaseAsIamUser"
        actions   = ["rds-db:connect"]
        resources = [local.rds_db_user_arns[k]]
      }]
    }
  }

  irsa = merge(
    local.database_irsa,
    {
      evaluation = {
        role_name       = "${var.name_prefix}-evaluation-service"
        namespace       = var.evaluation_namespace
        service_account = var.evaluation_service_account
        statements = concat(
          [{
            sid       = "SendEvaluationEvents"
            actions   = ["sqs:SendMessage", "sqs:GetQueueUrl", "sqs:GetQueueAttributes"]
            resources = [var.sqs_queue_arn]
          }],
          length(var.elasticache_connect_arns) == 0 ? [] : [{
            sid       = "ConnectToRedisAsIamUser"
            actions   = ["elasticache:Connect"]
            resources = var.elasticache_connect_arns
          }],
        )
      }
      analytics = {
        role_name       = "${var.name_prefix}-analytics-service"
        namespace       = var.analytics_namespace
        service_account = var.analytics_service_account
        statements = [
          {
            sid = "ConsumeEvaluationEvents"
            actions = [
              "sqs:ReceiveMessage",
              "sqs:DeleteMessage",
              "sqs:ChangeMessageVisibility",
              "sqs:GetQueueUrl",
              "sqs:GetQueueAttributes",
            ]
            resources = [var.sqs_queue_arn]
          },
          {
            sid       = "WriteAnalytics"
            actions   = ["dynamodb:PutItem", "dynamodb:DescribeTable"]
            resources = [var.dynamodb_table_arn]
          },
        ]
      }
    },
    var.create_keda_role ? {
      keda = {
        role_name       = "${var.name_prefix}-keda-operator"
        namespace       = var.keda_namespace
        service_account = var.keda_service_account
        statements = [{
          sid       = "ReadQueueDepth"
          actions   = ["sqs:GetQueueAttributes", "sqs:GetQueueUrl"]
          resources = [var.sqs_queue_arn]
        }]
      }
    } : {}
  )
}

data "aws_iam_policy_document" "assume" {
  for_each = local.irsa

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${var.oidc_provider_url}:sub"
      values   = ["system:serviceaccount:${each.value.namespace}:${each.value.service_account}"]
    }

    condition {
      test     = "StringEquals"
      variable = "${var.oidc_provider_url}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "permissions" {
  for_each = local.irsa

  dynamic "statement" {
    for_each = each.value.statements

    content {
      sid       = statement.value.sid
      actions   = statement.value.actions
      resources = statement.value.resources
    }
  }
}

resource "aws_iam_role" "irsa" {
  for_each = local.irsa

  name               = each.value.role_name
  assume_role_policy = data.aws_iam_policy_document.assume[each.key].json

  tags = merge(local.tags, {
    Name = each.value.role_name
  })
}

resource "aws_iam_role_policy" "irsa" {
  for_each = local.irsa

  name   = "${var.name_prefix}-${each.key}"
  role   = aws_iam_role.irsa[each.key].id
  policy = data.aws_iam_policy_document.permissions[each.key].json
}

# Acesso ao cluster para usuários/roles IAM já existentes (EKS Access Entries).
resource "aws_eks_access_entry" "admin" {
  for_each = var.cluster_name == null ? toset([]) : toset(var.cluster_admin_principal_arns)

  cluster_name  = var.cluster_name
  principal_arn = each.value
  type          = "STANDARD"

  tags = merge(local.tags, {
    Name = "${var.cluster_name}-admin-access"
  })
}

resource "aws_eks_access_policy_association" "admin" {
  for_each = aws_eks_access_entry.admin

  cluster_name  = var.cluster_name
  principal_arn = each.value.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}
