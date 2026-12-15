# ADR-0002: 6-Account AWS Organizations Topology

## Status
Accepted

## Context
Running workloads, networking, and security auditing inside a single AWS account creates blast-radius risks, noisy IAM boundaries, and poor FinOps attribution.

## Decision
Adopt a 6-account AWS Organizations topology across three OUs:
- **Management**: `management` (Organizations, SCPs, billing, centralized Terraform remote state)
- **Security OU**: `security` (centralized CloudTrail, GuardDuty, Config)
- **Infrastructure OU**: `network` (Transit Gateway / Shared VPC), `shared-services` (ECR, CI runners)
- **Workloads OU**: `workload-dev`, `workload-prod`

### Cross-Account Provisioning & Execution Model
- **Dynamic `assume_role` via `live/root.hcl`**: Every stack under `live/accounts/<account_name>/*` resolves its target AWS Account ID dynamically via a Terragrunt `dependency` on `live/org/accounts/<account_name>` (zero hardcoded account IDs) and configures `provider "aws"` with `assume_role` (`OrganizationAccountAccessRole` by default, overridable via `TG_ASSUME_ROLE_NAME`) and `allowed_account_ids`.
- **Optional Account ID Overrides**: Individual member account IDs can be overridden with `TG_ACCOUNT_ID_<ACCOUNT>` (e.g., `TG_ACCOUNT_ID_NETWORK`, `TG_ACCOUNT_ID_WORKLOAD_DEV`, `TG_ACCOUNT_ID_WORKLOAD_PROD`) when targeting pre-existing accounts outside `live/org/`.
- **Centralized Remote State**: S3 state buckets remain in the `management` account using base execution credentials (avoiding circular bootstrap dependencies), with per-account/per-stack state keys.
- **Cross-Account Networking via AWS RAM**: `ram.amazonaws.com` is enabled in AWS Organizations, and the `network` account's Transit Gateway automatically shares itself with `workload-dev` and `workload-prod` (`ram_allow_external_principals = false`).

## Consequences
- Strong blast-radius isolation and clear FinOps cost allocation per account/OU.
- Resources for each member account are guaranteed to be provisioned strictly inside that account (`assume_role` + `allowed_account_ids`), never leaking into the `management` account.
- Guardrails enforced via SCPs (IMDSv2 required, region lock, CloudTrail deletion protection).
