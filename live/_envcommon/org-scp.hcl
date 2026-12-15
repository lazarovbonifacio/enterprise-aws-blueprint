terraform {
  source = "tfr:///cloudposse/service-control-policies/aws?version=0.16.0"
}

inputs = {
  service_control_policy_description = "Enforces root lock, IMDSv2, CloudTrail/Config protection, and allowed regions."
  service_control_policy_statements = [
    {
      sid       = "DenyRootUserActions"
      effect    = "Deny"
      actions   = ["*"]
      resources = ["*"]
      condition = [
        {
          test     = "StringLike"
          variable = "aws:PrincipalArn"
          values   = ["arn:aws:iam::*:root"]
        }
      ]
    },
    {
      sid       = "RequireIMDSv2"
      effect    = "Deny"
      actions   = ["ec2:RunInstances"]
      resources = ["arn:aws:ec2:*:*:instance/*"]
      condition = [
        {
          test     = "StringNotEquals"
          variable = "ec2:MetadataHttpTokens"
          values   = ["required"]
        }
      ]
    },
    {
      sid    = "ProtectCloudTrailAndConfig"
      effect = "Deny"
      actions = [
        "cloudtrail:DeleteTrail",
        "cloudtrail:StopLogging",
        "cloudtrail:UpdateTrail",
        "config:DeleteConfigurationRecorder",
        "config:StopConfigurationRecorder",
      ]
      resources = ["*"]
    },
    {
      sid    = "RestrictRegions"
      effect = "Deny"
      not_actions = [
        "iam:*",
        "organizations:*",
        "sts:*",
        "support:*",
      ]
      resources = ["*"]
      condition = [
        {
          test     = "StringNotEquals"
          variable = "aws:RequestedRegion"
          values   = ["us-east-1", "us-west-2"]
        }
      ]
    }
  ]
}
