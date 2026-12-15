include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "envcommon" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/_envcommon/vpc.hcl"
}

locals {
  floci = tobool(get_env("TG_FLOCI", "false"))
}

inputs = {
  cidr                   = "10.10.0.0/16"
  azs                    = ["us-east-1a", "us-east-1b", "us-east-1c"]
  public_subnets         = ["10.10.0.0/20", "10.10.16.0/20", "10.10.32.0/20"]
  private_subnets        = ["10.10.48.0/20", "10.10.64.0/20", "10.10.80.0/20"]
  single_nat_gateway     = false
  one_nat_gateway_per_az = true

  # Mock on-premises Customer Gateway peer (RFC 5737 TEST-NET-2) for Site-to-Site VPN.
  # Skipped under TG_FLOCI=true because Floci does not model Site-to-Site VPN connections
  # (and Floci <= 2.2.0 does not implement CreateCustomerGateway).
  customer_gateways = local.floci ? {} : {
    onprem_mock = {
      bgp_asn     = 65000
      ip_address  = "198.51.100.10"
      device_name = "mock-onprem-router"
    }
  }
}
