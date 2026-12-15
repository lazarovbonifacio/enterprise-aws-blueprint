include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "envcommon" {
  path = "${dirname(find_in_parent_folders("root.hcl"))}/_envcommon/org-account.hcl"
}

dependency "ou" {
  config_path = "../../ous/workloads"

  mock_outputs = {
    ou_id = ["ou-0000-00000003"]
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

inputs = {
  name      = "workload-prod"
  email     = "aws-prod@example.com"
  parent_id = dependency.ou.outputs.ou_id[0]
}
