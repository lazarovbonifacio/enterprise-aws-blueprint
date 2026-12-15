terraform {
  source = "tfr:///terraform-aws-modules/vpn-gateway/aws?version=4.0.1"
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  environment  = local.account_vars.locals.environment
  floci        = tobool(get_env("TG_FLOCI", "false"))
}

inputs = {
  create_vpn_connection             = !local.floci
  create_vpn_gateway_attachment     = false
  connect_to_transit_gateway        = true
  vpn_connection_static_routes_only = false

  # RFC 3927 inside tunnel CIDRs; pre-shared keys are left unset so AWS generates them securely.
  tunnel1_inside_cidr = "169.254.10.0/30"
  tunnel2_inside_cidr = "169.254.10.4/30"
}
