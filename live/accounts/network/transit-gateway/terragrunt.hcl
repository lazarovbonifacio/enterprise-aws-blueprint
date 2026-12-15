include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "envcommon" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/_envcommon/transit-gateway.hcl"
}

locals {
  extra_ram_principals      = compact(split(",", get_env("TG_TGW_RAM_PRINCIPALS", "")))
  workload_dev_id_override  = get_env("TG_ACCOUNT_ID_WORKLOAD_DEV", "")
  workload_prod_id_override = get_env("TG_ACCOUNT_ID_WORKLOAD_PROD", "")
}

dependency "vpc" {
  config_path = "../vpc"

  mock_outputs = {
    vpc_id                  = "vpc-00000000000000000"
    private_subnets         = ["subnet-00000000000000001", "subnet-00000000000000002", "subnet-00000000000000003"]
    private_route_table_ids = ["rtb-00000000000000001", "rtb-00000000000000002", "rtb-00000000000000003"]
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan", "destroy"]
}

dependency "workload_dev_account" {
  enabled     = local.workload_dev_id_override == ""
  config_path = "../../../org/accounts/workload-dev"

  mock_outputs = {
    id = ["222222222222"]
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan", "destroy"]
}

dependency "workload_prod_account" {
  enabled     = local.workload_prod_id_override == ""
  config_path = "../../../org/accounts/workload-prod"

  mock_outputs = {
    id = ["333333333333"]
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan", "destroy"]
}

inputs = {
  create_tgw      = true
  amazon_side_asn = 64512

  share_tgw                     = true
  ram_allow_external_principals = false
  ram_principals = distinct(compact(concat(
    [
      local.workload_dev_id_override != "" ? local.workload_dev_id_override : try(dependency.workload_dev_account.outputs.id[0], dependency.workload_dev_account.outputs.id, ""),
      local.workload_prod_id_override != "" ? local.workload_prod_id_override : try(dependency.workload_prod_account.outputs.id[0], dependency.workload_prod_account.outputs.id, ""),
    ],
    local.extra_ram_principals,
  )))

  vpc_attachments = {
    vpc_network = {
      vpc_id                                          = dependency.vpc.outputs.vpc_id
      subnet_ids                                      = dependency.vpc.outputs.private_subnets
      dns_support                                     = true
      transit_gateway_default_route_table_association = true
      transit_gateway_default_route_table_propagation = true
      vpc_route_table_ids                             = dependency.vpc.outputs.private_route_table_ids
      tgw_destination_cidr                            = "192.168.0.0/16"
    }
  }
}
