include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "envcommon" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/_envcommon/vpn-gateway.hcl"
}

dependency "vpc" {
  config_path = "../vpc"

  mock_outputs = {
    vpc_id  = "vpc-00000000000000000"
    cgw_ids = ["cgw-00000000000000000"]
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan", "destroy"]
}

dependency "tgw" {
  config_path = "../transit-gateway"

  mock_outputs = {
    ec2_transit_gateway_id = "tgw-00000000000000000"
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan", "destroy"]
}

inputs = {
  vpc_id              = dependency.vpc.outputs.vpc_id
  customer_gateway_id = try(dependency.vpc.outputs.cgw_ids[0], "cgw-00000000000000000")
  transit_gateway_id  = dependency.tgw.outputs.ec2_transit_gateway_id

  tags = {
    Name       = "vpn-network-onprem-mock"
    MockPeer   = "true"
    PeerIP     = "198.51.100.10"
    OnPremCIDR = "192.168.0.0/16"
    Routing    = "BGP"
  }
}
