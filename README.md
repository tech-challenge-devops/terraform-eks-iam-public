# terraform-eks-iam

Módulo Terraform com as permissões AWS dos pods do ToggleMaster via **IRSA**
(IAM Roles for Service Accounts), sem dar permissão ao nó inteiro:

| Role | ServiceAccount | Permissões |
| --- | --- | --- |
| `<prefixo>-evaluation-service` | `evaluation/evaluation-service` | `sqs:SendMessage` na fila |
| `<prefixo>-analytics-service` | `analytics/analytics-service` | ler/apagar da fila, `dynamodb:PutItem` na tabela |
| `<prefixo>-keda-operator` (opcional) | `keda/keda-operator` | `sqs:GetQueueAttributes`, para o KEDA escalar pela fila |

Opcionalmente dá acesso de admin ao cluster a usuários/roles IAM existentes por
**EKS Access Entries** (exige `authentication_mode` `API` ou
`API_AND_CONFIG_MAP` no `terraform-eks-cluster`).

> Opção B (conta própria). Na AWS Academy não é possível criar roles IAM: use a
> `LabRole` dos nós e não aplique este módulo.

Consumido pelo [`terraform-eks-infra`](https://github.com/tech-challenge-devops/terraform-eks-infra-public).

## Uso

```hcl
module "iam" {
  source = "git::https://github.com/tech-challenge-devops/terraform-eks-iam-public.git?ref=v1.0.0"

  name_prefix        = "togglemaster-dev"
  oidc_provider_arn  = module.eks.oidc_provider_arn
  oidc_provider_url  = module.eks.oidc_provider_url
  sqs_queue_arn      = module.sqs.queue_arn
  dynamodb_table_arn = module.dynamodb.table_arn

  cluster_name                 = module.eks.cluster_name
  cluster_admin_principal_arns = ["arn:aws:iam::123456789012:user/fulano"]

  tags = local.common_tags
}
```

## No Kubernetes

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: analytics-service
  namespace: analytics
  annotations:
    eks.amazonaws.com/role-arn: <analytics_irsa_role_arn>
```

Use `serviceAccountName: analytics-service` no Deployment. O SDK da AWS (boto3 e
aws-sdk-go) pega as credenciais sozinho: não coloque access keys em Secrets.

Para o KEDA, anote a ServiceAccount `keda-operator` com `keda_irsa_role_arn`
(no Helm: `podIdentity.aws.irsa.enabled=true` e
`podIdentity.aws.irsa.roleArn=<arn>`) e use `identityOwner: operator` no
`TriggerAuthentication`.

## Login no banco e no Redis por IAM

- `service_database_access` cria, para cada serviço informado, a role `<prefixo>-<serviço>-service`
  com **só** `rds-db:connect` em `arn:aws:rds-db:<região>:<conta>:dbuser:<resource_id>/<usuário>`.
  O `resource_id` vem do output `resource_ids` do módulo RDS; o usuário precisa existir no banco com
  `GRANT rds_iam`. O ARN da role sai em `service_irsa_role_arns`.
- `elasticache_connect_arns` acrescenta `elasticache:Connect` à role do evaluation-service (ARNs do grupo de
  replicação e do usuário, outputs do módulo terraform-eks-redis).

## Variáveis

| Nome | Padrão | Descrição |
| --- | --- | --- |
| `name_prefix` | — | Prefixo das roles |
| `oidc_provider_arn` / `oidc_provider_url` | — | Do `terraform-eks-cluster` |
| `evaluation_namespace` | `evaluation` | Namespace do evaluation-service |
| `analytics_namespace` | `analytics` | Namespace do analytics-service |
| `evaluation_service_account` | `evaluation-service` | ServiceAccount |
| `analytics_service_account` | `analytics-service` | ServiceAccount |
| `sqs_queue_arn` | — | Fila de eventos |
| `dynamodb_table_arn` | — | Tabela de analytics |
| `create_keda_role` | `true` | Role do KEDA |
| `keda_namespace` / `keda_service_account` | `keda` / `keda-operator` | Onde o KEDA roda |
| `cluster_name` | `null` | Cluster das Access Entries |
| `cluster_admin_principal_arns` | `[]` | Quem ganha admin no cluster |
| `tags` | `{}` | Tags |

## Outputs

`evaluation_irsa_role_arn`, `analytics_irsa_role_arn`, `keda_irsa_role_arn`,
`cluster_admin_principal_arns`.

## Tags e custos

Todo recurso que aceita tag recebe, além das tags de `var.tags`:

| Tag | Valor neste módulo |
| --- | --- |
| `Module` | `terraform-eks-iam` (de qual repositório o recurso vem) |
| `Component` | `iam` (agrupa o custo por tipo de componente) |
| `Name` | o nome de cada role (`<name_prefix>-evaluation-service`, `-analytics-service`, `-keda-operator`) |

`Project`, `Environment`, `Application` e `CostCenter` vêm de `var.tags`:
o `terraform-eks-infra` passa as mesmas tags a todos os módulos. No Cost
Explorer, ative essas tags em *Billing → Cost allocation tags* e filtre ou
agrupe por elas (as tags demoram até 24 horas para aparecer).
