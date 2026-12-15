# Disaster Recovery Plan

## Recovery Objectives

| Tier / Component | RPO | RTO | Strategy |
| :--- | :--- | :--- | :--- |
| **IaC & GitOps Definitions** | `0` (Git) | `< 15 min` | Versioned in Git; Terragrunt + ArgoCD reconciliation |
| **EKS Control Plane & Stateless Workloads** | `0` (Git) | `< 30 min` | Multi-AZ control plane; full cluster rebuild via `terragrunt run-all apply` + Karpenter JIT |
| **Kubernetes Cluster State / PVCs** | `15 min` | `< 30 min` | Velero scheduled backups to versioned, KMS-encrypted S3 bucket with Object Lock (WORM) + Cross-Region Replication (CRR) |
| **OpenTofu Remote State** | `0` (S3 Versioning) | `< 10 min` | S3 bucket versioning + Object Lock + CRR |

## Backup Immutability & Security

- S3 state and Velero backup buckets enforce:
  - Server-side encryption with customer-managed KMS keys (`SSE-KMS`).
  - Bucket versioning and Object Lock (`COMPLIANCE` or `GOVERNANCE` mode) to prevent ransomware or accidental deletion.
  - Public access block (`block_public_acls`, `block_public_policy`, `ignore_public_acls`, `restrict_public_buckets`).

## Failover & Failback Procedure

1. **Detection**: Prometheus/Alertmanager triggers `ClusterControlPlaneDown` or regional outage alert.
2. **Failover**:
   - Update `aws_region` in `live/accounts/prod/env.hcl` to the secondary DR region (`us-west-2`).
   - Run `terragrunt run-all apply` for `vpc` and `eks` in the DR region.
   - Restore Kubernetes manifests and stateful PVCs via `velero restore create --from-backup <latest>`.
   - Update Route53 weighted/failover DNS records to point to the DR ingress ALB.
3. **Failback**:
   - Once the primary region (`us-east-1`) stabilizes, re-reconcile primary IaC, sync data from the DR Velero backup, shift DNS back gradually, and decommission temporary DR compute.
4. **Testing Cadence**: Quarterly game-day restore test in `workload-dev` / staging verifying RPO/RTO compliance.
