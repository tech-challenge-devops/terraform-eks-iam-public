locals {
  # Tags de todos os recursos do módulo. Project, Environment, Application e
  # CostCenter chegam por var.tags (definidas no terraform-eks-infra); Module e
  # Component identificam de onde o recurso vem, para rastrear e somar custos.
  tags = merge(var.tags, {
    Module    = "terraform-eks-iam"
    Component = "iam"
  })
}
