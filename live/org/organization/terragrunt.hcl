include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "tfr:///boldlink/organizations/aws?version=1.0.1"
}

inputs = {
  create_organization = true
  feature_set         = "ALL"
  enabled_policy_types = [
    "SERVICE_CONTROL_POLICY",
  ]
  aws_service_access_principals = [
    "cloudtrail.amazonaws.com",
    "config.amazonaws.com",
    "guardduty.amazonaws.com",
    "ram.amazonaws.com",
    "sso.amazonaws.com",
  ]
}
