# Disaster Recovery Plan

## Recovery Objectives

| Tier / Component | RPO | RTO | Strategy |
| :--- | :--- | :--- | :--- |
| **IaC Definitions (Git)** | `0` (Git) | `< 15 min` | Versioned in Git; OpenTofu + Terragrunt wave reconciliation (`ansible/playbooks/deploy-waves.yml`) |
| **Organizations, VPCs & Transit Gateway** | `0` (Git) | `< 20 min` | Multi-account foundation and networking rebuilt via `live/org` and `live/accounts/*/{vpc,transit-gateway,tgw-attachment}` |
| **EKS Control Plane & Managed Node Groups** | `0` (Git) | `< 30 min` | Multi-AZ control plane, Managed Node Groups, and native `aws_eks_addon` resources rebuilt via Waves 2–3 |
| **AWS Stateful Data (EBS / Volumes)** | `15 min` | `< 30 min` | AWS Backup scheduled encrypted snapshots to a KMS-encrypted vault with Vault Lock (WORM) + Cross-Region Copy |
| **OpenTofu Remote State** | `0` (S3 Versioning) | `< 10 min` | S3 bucket versioning + Object Lock + Cross-Region Replication (CRR) |

## Backup Immutability & Security

- S3 remote state buckets and AWS Backup vaults enforce:
  - Server-side encryption with customer-managed KMS keys (`SSE-KMS`).
  - Bucket versioning / Object Lock and AWS Backup Vault Lock (`COMPLIANCE` or `GOVERNANCE` mode) to prevent ransomware or accidental deletion.
  - S3 Public Access Block (`block_public_acls`, `block_public_policy`, `ignore_public_acls`, `restrict_public_buckets`) and TLS-only bucket policies.

## Failover & Failback Procedure

1. **Detection**: Amazon CloudWatch Alarms, AWS Health events, or Route53 health checks detect a regional outage or EKS control-plane degradation.
2. **Failover**:
   - Update `aws_region` in `live/accounts/workload-prod/account.hcl` (and `network/account.hcl` if regional transit is active) to the secondary DR region (`us-west-2`).
   - Run Terragrunt Waves 1–3 (`vpc`, `transit-gateway`, `tgw-attachment`, `eks`, `eks-addons`) in the DR region.
   - Restore stateful EBS volumes or AWS-managed resources from cross-region AWS Backup recovery points.
   - Update Route53 weighted/failover DNS records to route traffic to the DR region endpoints.
3. **Failback**:
   - Once the primary region (`us-east-1`) stabilizes, reconcile primary IaC stacks, replicate updated data from DR AWS Backup recovery points, shift Route53 DNS traffic back gradually, and decommission temporary DR compute.
4. **Testing Cadence**: Quarterly game-day restore test in `workload-dev` verifying RPO/RTO compliance.
