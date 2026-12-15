locals {
  account_vars        = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  account_name        = local.account_vars.locals.account_name
  aws_region          = local.account_vars.locals.aws_region
  environment         = local.account_vars.locals.environment
  is_member_account   = local.account_name != "management"
  account_env_key     = "TG_ACCOUNT_ID_${upper(replace(local.account_name, "-", "_"))}"
  account_id_override = get_env(local.account_env_key, "")
  assume_role_name    = get_env("TG_ASSUME_ROLE_NAME", "OrganizationAccountAccessRole")
  skip_assume_role    = tobool(get_env("TG_SKIP_ASSUME_ROLE", "false"))
  live_dir            = dirname(find_in_parent_folders("root.hcl"))
  offline             = tobool(get_env("TG_OFFLINE", "false"))
  floci               = tobool(get_env("TG_FLOCI", "false"))
  floci_endpoint      = get_env("AWS_ENDPOINT_URL", "http://localhost:4566")
}

dependency "org_account" {
  enabled     = local.is_member_account && local.account_id_override == ""
  config_path = local.is_member_account ? "${local.live_dir}/org/accounts/${local.account_name}" : "${local.live_dir}/org/organization"

  mock_outputs = {
    id = ["111111111111"]
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan", "destroy"]
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "aws" {
  region = "${local.aws_region}"
%{if local.is_member_account && !local.skip_assume_role}
%{if !local.floci}
  allowed_account_ids = ["${local.account_id_override != "" ? local.account_id_override : try(dependency.org_account.outputs.id[0], dependency.org_account.outputs.id, "111111111111")}"]
%{endif}

  assume_role {
    role_arn     = "arn:aws:iam::${local.account_id_override != "" ? local.account_id_override : try(dependency.org_account.outputs.id[0], dependency.org_account.outputs.id, "111111111111")}:role/${local.assume_role_name}"
    session_name = "terragrunt-${local.account_name}"
  }
%{endif}
%{if local.floci}
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_metadata_api_check     = true
%{endif}

  default_tags {
    tags = {
      ManagedBy   = "OpenTofu-Terragrunt"
      Account     = "${local.account_name}"
      Environment = "${local.environment}"
      Blueprint   = "enterprise-aws-blueprint"
    }
  }
}
EOF
}

remote_state {
  backend = local.offline ? "local" : "s3"
  config = [
    {
      path = "${get_terragrunt_dir()}/.terraform.offline.tfstate"
    },
    {
      encrypt                     = true
      bucket                      = "enterprise-blueprint-tfstate-${local.account_name}-${local.aws_region}"
      key                         = "${path_relative_to_include()}/terraform.tfstate"
      region                      = local.aws_region
      use_path_style              = true
      skip_credentials_validation = true
      skip_metadata_api_check     = true
      skip_region_validation      = true
      use_lockfile                = true
      endpoints = {
        s3  = local.floci_endpoint
        sts = local.floci_endpoint
      }
    },
    {
      encrypt      = true
      use_lockfile = true
      bucket       = "enterprise-blueprint-tfstate-${local.account_name}-${local.aws_region}"
      key          = "${path_relative_to_include()}/terraform.tfstate"
      region       = local.aws_region
    }
  ][local.offline ? 0 : (local.floci ? 1 : 2)]
  generate = {
    path      = "backend.tf"
    if_exists = "overwrite_terragrunt"
  }
}
