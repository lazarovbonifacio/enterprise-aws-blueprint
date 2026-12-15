data "aws_eks_addon_version" "this" {
  for_each = {
    for k, v in var.addons : k => v
    if v.addon_version == null && var.kubernetes_version != null
  }

  addon_name         = each.key
  kubernetes_version = var.kubernetes_version
  most_recent        = each.value.most_recent
}

resource "aws_eks_addon" "this" {
  for_each = var.addons

  cluster_name                = var.cluster_name
  addon_name                  = each.key
  addon_version               = each.value.addon_version != null ? each.value.addon_version : try(data.aws_eks_addon_version.this[each.key].version, null)
  configuration_values        = each.value.configuration_values
  preserve                    = each.value.preserve
  resolve_conflicts_on_create = each.value.resolve_conflicts_on_create
  resolve_conflicts_on_update = each.value.resolve_conflicts_on_update
  service_account_role_arn    = each.value.service_account_role_arn

  tags = merge(var.tags, each.value.tags)

  timeouts {
    create = "15m"
    update = "15m"
    delete = "15m"
  }
}
