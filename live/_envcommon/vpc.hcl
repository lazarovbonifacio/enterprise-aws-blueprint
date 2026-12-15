terraform {
  source = "tfr:///terraform-aws-modules/vpc/aws?version=6.9.0"
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  environment  = local.account_vars.locals.environment
  is_workload  = contains(["dev", "prod"], local.environment)
  cluster_name = "eks-${local.environment}"
}

inputs = {
  name = "blueprint-${local.environment}"

  enable_dns_hostnames    = true
  enable_dns_support      = true
  map_public_ip_on_launch = false

  enable_nat_gateway     = true
  single_nat_gateway     = local.environment != "prod"
  one_nat_gateway_per_az = local.environment == "prod"

  manage_default_security_group  = true
  default_security_group_ingress = []
  default_security_group_egress  = []

  enable_flow_log                                 = true
  create_flow_log_cloudwatch_log_group            = true
  create_flow_log_cloudwatch_iam_role             = true
  flow_log_traffic_type                           = "ALL"
  flow_log_cloudwatch_log_group_retention_in_days = 90

  public_subnet_tags = local.is_workload ? {
    "kubernetes.io/role/elb"                      = "1"
    "kubernetes.io/cluster/${local.cluster_name}" = "shared"
  } : {}

  private_subnet_tags = local.is_workload ? {
    "kubernetes.io/role/internal-elb"             = "1"
    "kubernetes.io/cluster/${local.cluster_name}" = "shared"
    "karpenter.sh/discovery"                      = local.cluster_name
  } : {}
}
