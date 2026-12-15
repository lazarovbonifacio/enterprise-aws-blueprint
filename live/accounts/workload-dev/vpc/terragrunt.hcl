include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "envcommon" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/_envcommon/vpc.hcl"
}

inputs = {
  cidr                   = "10.20.0.0/16"
  azs                    = ["us-east-1a", "us-east-1b"]
  public_subnets         = ["10.20.0.0/20", "10.20.16.0/20"]
  private_subnets        = ["10.20.32.0/20", "10.20.48.0/20"]
  single_nat_gateway     = true
  one_nat_gateway_per_az = false
}
