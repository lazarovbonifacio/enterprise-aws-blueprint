include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "envcommon" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/_envcommon/vpc.hcl"
}

inputs = {
  cidr                   = "10.30.0.0/16"
  azs                    = ["us-east-1a", "us-east-1b", "us-east-1c"]
  public_subnets         = ["10.30.0.0/20", "10.30.16.0/20", "10.30.32.0/20"]
  private_subnets        = ["10.30.48.0/20", "10.30.64.0/20", "10.30.80.0/20"]
  single_nat_gateway     = false
  one_nat_gateway_per_az = true
}
