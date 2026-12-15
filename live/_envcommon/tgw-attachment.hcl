terraform {
  source = "tfr:///terraform-aws-modules/transit-gateway/aws?version=3.3.1"
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  environment  = local.account_vars.locals.environment
  floci        = tobool(get_env("TG_FLOCI", "false"))
}

dependency "vpc" {
  config_path = "../vpc"

  mock_outputs = {
    vpc_id                  = "vpc-00000000000000000"
    private_subnets         = ["subnet-00000000000000001", "subnet-00000000000000002"]
    private_route_table_ids = ["rtb-00000000000000001", "rtb-00000000000000002"]
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan", "destroy"]
}

dependency "tgw" {
  config_path = "../../network/transit-gateway"

  mock_outputs = {
    ec2_transit_gateway_id = "tgw-00000000000000000"
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan", "destroy"]
}

inputs = {
  name       = "tgw-attachment-${local.environment}"
  create_tgw = false
  share_tgw  = false

  # Skipped under TG_FLOCI=true because Floci isolates EC2 Transit Gateways per account ID
  # and does not resolve cross-account RAM resource shares for member-account attachments.
  vpc_attachments = local.floci ? {} : {
    "vpc_${local.environment}" = {
      tgw_id               = try(dependency.tgw.outputs.ec2_transit_gateway_id, "")
      vpc_id               = dependency.vpc.outputs.vpc_id
      subnet_ids           = dependency.vpc.outputs.private_subnets
      dns_support          = true
      vpc_route_table_ids  = dependency.vpc.outputs.private_route_table_ids
      tgw_destination_cidr = "192.168.0.0/16"
    }
  }
}
