terraform {
  source = "tfr:///terraform-aws-modules/eks/aws//modules/karpenter?version=21.30.2"
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  environment  = local.account_vars.locals.environment
  cluster_name = "eks-${local.environment}"
}

dependency "eks" {
  config_path = "../eks"

  mock_outputs = {
    cluster_name = local.cluster_name
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

dependencies {
  paths = ["../eks-addons"]
}

inputs = {
  cluster_name                    = dependency.eks.outputs.cluster_name
  namespace                       = "karpenter"
  service_account                 = "karpenter"
  create_pod_identity_association = true
  enable_spot_termination         = true
  queue_managed_sse_enabled       = true

  node_iam_role_name            = "${local.cluster_name}-node-role"
  node_iam_role_use_name_prefix = false
  node_iam_role_additional_policies = {
    AmazonSSMManagedInstanceCore = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  }
}
