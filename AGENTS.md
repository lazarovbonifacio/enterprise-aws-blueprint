# Operational & Agent Conventions

- **IaC Engine**: OpenTofu (`>= 1.8`) + Terragrunt (`>= 0.68`). Do not introduce BSL-licensed Terraform-only syntax.
- **Security Baseline**:
  - No hardcoded secrets, account IDs, or credentials.
  - All Kubernetes workloads must comply with **Pod Security Standards (Restricted)**: `runAsNonRoot: true`, `readOnlyRootFilesystem: true`, `allowPrivilegeEscalation: false`, `capabilities.drop: ["ALL"]`.
  - All EC2/EKS nodes require IMDSv2 (`http_tokens = "required"`) and encrypted EBS volumes.
- **Validation Gates**:
  - Run `terragrunt --working-dir live hcl format --check` and `terragrunt --working-dir live hcl validate` on every IaC change.
  - Run `TG_OFFLINE=true terragrunt --working-dir live run --all --non-interactive -- validate` when validating community modules offline.
  - Run `trivy config --skip-dirs '**/.terragrunt-cache' .` for CIS/misconfiguration checks.
  - Run `kubeconform` and `kyverno test` on `platform/` changes.
- **Documentation Sync**: Keep `README.md`, `docs/dr-plan.md`, and `docs/adr/` aligned with any structural change.
