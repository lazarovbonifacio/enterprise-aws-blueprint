variable "cluster_name" {
  description = "Name of the target Amazon EKS cluster."
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version of the target EKS cluster used to resolve most_recent addon versions."
  type        = string
  default     = null
}

variable "addons" {
  description = "Map of Amazon EKS post-compute addons to manage via aws_eks_addon."
  type = map(object({
    addon_version               = optional(string)
    most_recent                 = optional(bool, true)
    configuration_values        = optional(string)
    preserve                    = optional(bool, true)
    resolve_conflicts_on_create = optional(string, "OVERWRITE")
    resolve_conflicts_on_update = optional(string, "OVERWRITE")
    service_account_role_arn    = optional(string)
    tags                        = optional(map(string), {})
  }))
  default = {}
}

variable "tags" {
  description = "Common tags applied to all managed EKS addons."
  type        = map(string)
  default     = {}
}
