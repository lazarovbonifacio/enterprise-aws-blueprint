terraform {
  source = "tfr:///terraform-aws-modules/eks/aws?version=21.30.2"
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  environment  = local.account_vars.locals.environment
  cluster_name = "eks-${local.environment}"
  floci        = tobool(get_env("TG_FLOCI", "false"))
}

dependency "vpc" {
  config_path = "../vpc"

  mock_outputs = {
    vpc_id          = "vpc-00000000000000000"
    private_subnets = ["subnet-00000000000000001", "subnet-00000000000000002", "subnet-00000000000000003"]
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

inputs = {
  name                    = local.cluster_name
  kubernetes_version      = local.floci ? "1.32" : "1.37"
  dataplane_wait_duration = local.floci ? "90s" : "30s"

  vpc_id     = dependency.vpc.outputs.vpc_id
  subnet_ids = dependency.vpc.outputs.private_subnets

  endpoint_private_access = true
  endpoint_public_access  = false
  authentication_mode     = "API_AND_CONFIG_MAP"

  enabled_log_types = [
    "api",
    "audit",
    "authenticator",
    "controllerManager",
    "scheduler",
  ]
  cloudwatch_log_group_retention_in_days = 14

  create_kms_key                  = true
  enable_kms_key_rotation         = true
  kms_key_deletion_window_in_days = 7
  encryption_config = {
    resources = ["secrets"]
  }

  # Hybrid addon split: keep only before_compute bootstrap addons in the cluster unit;
  # post-compute addons (coredns, kube-proxy) are managed externally by ../eks-addons.
  addons = {
    eks-pod-identity-agent = {
      before_compute = true
      most_recent    = true
    }
    vpc-cni = {
      before_compute = true
      most_recent    = true
    }
  }

  node_security_group_tags = {
    "karpenter.sh/discovery" = local.cluster_name
  }

  eks_managed_node_groups = {
    system = {
      ami_type                       = "AL2023_x86_64_STANDARD"
      use_latest_ami_release_version = !local.floci
      instance_types                 = ["t3.medium", "t3a.medium"]
      min_size                       = 2
      max_size                       = 4
      desired_size                   = 2

      taints = {
        critical_addons = {
          key    = "CriticalAddonsOnly"
          value  = "true"
          effect = "NO_SCHEDULE"
        }
      }

      metadata_options = {
        http_endpoint               = "enabled"
        http_tokens                 = "required"
        http_put_response_hop_limit = 2
      }
    }
  }
}
