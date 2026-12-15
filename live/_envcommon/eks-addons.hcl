terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/../modules/eks-addons"
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  environment  = local.account_vars.locals.environment
  cluster_name = "eks-${local.environment}"
  floci        = tobool(get_env("TG_FLOCI", "false"))
}

dependency "eks" {
  config_path = "../eks"

  mock_outputs = {
    cluster_name    = local.cluster_name
    cluster_version = local.floci ? "1.32" : "1.37"
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

inputs = {
  cluster_name       = dependency.eks.outputs.cluster_name
  kubernetes_version = dependency.eks.outputs.cluster_version

  addons = {
    coredns = {
      most_recent                 = true
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = "OVERWRITE"
    }
    kube-proxy = {
      most_recent                 = true
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = "OVERWRITE"
    }
  }
}
