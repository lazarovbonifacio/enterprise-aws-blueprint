terraform {
  source = "tfr:///boldlink/organizations/aws?version=1.0.1"
}

inputs = {
  create_organization        = false
  role_name                  = "OrganizationAccountAccessRole"
  iam_user_access_to_billing = "DENY"
}
