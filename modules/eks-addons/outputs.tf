output "addons" {
  description = "Map of managed EKS addons and their resulting attributes."
  value = {
    for k, v in aws_eks_addon.this : k => {
      id            = v.id
      arn           = v.arn
      addon_version = v.addon_version
    }
  }
}
