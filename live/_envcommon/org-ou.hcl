terraform {
  source = "tfr:///boldlink/organizations/aws?version=1.0.1"
}

dependency "organization" {
  config_path = "../../organization"

  mock_outputs = {
    root_id = [["r-0000"]]
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

inputs = {
  create_organization = false
  ou_parent_id        = dependency.organization.outputs.root_id[0][0]
}
