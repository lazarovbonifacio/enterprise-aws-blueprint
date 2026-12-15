terraform {
  source = "tfr:///terraform-aws-modules/transit-gateway/aws?version=3.3.1"
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  environment  = local.account_vars.locals.environment
}

inputs = {
  name        = "tgw-${local.environment}"
  description = "Enterprise Transit Gateway (${local.environment})"

  enable_dns_support                     = true
  enable_vpn_ecmp_support                = true
  enable_auto_accept_shared_attachments  = true
  enable_default_route_table_association = true
  enable_default_route_table_propagation = true
}
