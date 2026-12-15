# Enterprise AWS Blueprint

Production-grade, DRY Infrastructure-as-Code (OpenTofu + Terragrunt) and Kubernetes platform blueprint addressing monolithic AWS accounts, uncontrolled EC2 compute expenditure, and slow cluster autoscaling during traffic spikes.

## Architecture

- **Multi-Account AWS Organizations**: 6-account layout (`management`, `security`, `shared-services`, `network`, `workload-dev`, `workload-prod`) with Organizational Units (OUs), Service Control Policies (SCPs) enforcing IMDSv2, region boundaries, root lock, and CloudTrail protection, and automatic cross-account `assume_role` isolation in `live/root.hcl`.
- **DRY OpenTofu + Terragrunt**: Hierarchical `live/root.hcl` and `live/_envcommon/` patterns eliminating state and provider boilerplate across accounts and environments. Member stacks under `live/accounts/<account>/*` dynamically resolve their target Account ID from `live/org/accounts/<account>` (no hardcoded IDs), assume `OrganizationAccountAccessRole` (overridable via `TG_ASSUME_ROLE_NAME`), enforce `allowed_account_ids`, and keep S3 remote state centralized in the `management` account. Optional overrides: `TG_ACCOUNT_ID_<ACCOUNT>` (e.g. `TG_ACCOUNT_ID_NETWORK`) and `TG_SKIP_ASSUME_ROLE=true`.
- **Amazon EKS + Karpenter JIT**: Sub-minute Just-in-Time node provisioning with Spot/On-Demand diversification, Graviton (`arm64`) + `amd64` support, and `WhenEmptyOrUnderutilized` consolidation.
- **KEDA Event-Driven Scaling + Prometheus Telemetry**: PromQL/queue-driven pod autoscaling (`ScaledObject`) paired with `kube-prometheus-stack` and actionable alerts.
- **Security & Compliance**: Pod Security Standards (Restricted) enforced via Kyverno, Trivy CIS config/secret scanning, and `kubeconform` schema validation.

```mermaid
flowchart TB
    Org["AWS Organizations (Management)"] --> Sec["Security OU (security)"]
    Org --> Infra["Infrastructure OU (network, shared-services)"]
    Org --> Work["Workloads OU (workload-dev, workload-prod)"]
    Work --> EKS["Amazon EKS (1.31+)"]
    EKS --> KEDA["KEDA ScaledObject"]
    KEDA -->|"Pending Pods"| Karpenter["Karpenter JIT"]
    Karpenter -->|"Spot / On-Demand EC2"| Nodes["Consolidated Nodes"]
    Nodes -->|"Metrics"| Prom["Prometheus & Grafana"]
    Prom -->|"PromQL Triggers"| KEDA
```

## Repository Layout

```text
.
├── ansible/
│   ├── ansible.cfg                       # Local Ansible orchestration config
│   ├── inventory/localhost.yml           # Localhost connection inventory
│   ├── playbooks/
│   │   ├── bootstrap-state-buckets.yml   # Idempotent S3 remote state bucket creation & CIS hardening
│   │   └── deploy-waves.yml              # Wave 0->3 Terragrunt orchestration + readiness gates
│   └── tasks/
│       └── ensure-s3-state-bucket.yml    # Reusable per-bucket S3 state provisioning tasks
├── docs/
│   ├── adr/                      # Architecture Decision Records
│   ├── dr-plan.md                # Disaster Recovery plan (RPO/RTO)
│   └── ia-project-framework/     # Tier 2 lifecycle state
├── modules/
│   └── eks-addons/               # External post-compute EKS addons (aws_eks_addon + for_each)
├── live/
│   ├── root.hcl                  # Shared S3/locking backend & provider generation
│   ├── _envcommon/               # DRY community & local module configs
│   │   ├── vpc.hcl               # terraform-aws-modules/vpc/aws (6.9.0)
│   │   ├── transit-gateway.hcl   # terraform-aws-modules/transit-gateway/aws (3.3.1)
│   │   ├── tgw-attachment.hcl    # terraform-aws-modules/transit-gateway/aws (3.3.1)
│   │   ├── vpn-gateway.hcl       # terraform-aws-modules/vpn-gateway/aws (4.0.1)
│   │   ├── eks.hcl               # terraform-aws-modules/eks/aws (21.30.2, before_compute addons only)
│   │   ├── eks-addons.hcl        # Local modules/eks-addons (coredns, kube-proxy)
│   │   ├── karpenter.hcl         # terraform-aws-modules/eks/aws//modules/karpenter (21.30.2)
│   │   ├── org-ou.hcl            # boldlink/organizations/aws (1.0.1)
│   │   ├── org-account.hcl       # boldlink/organizations/aws (1.0.1)
│   │   └── org-scp.hcl           # cloudposse/service-control-policies/aws (0.16.0)
│   ├── org/                      # Management account Organizations, OUs, accounts & SCPs
│   └── accounts/                 # 6-account environment stacks (network, workload-dev, workload-prod)
├── platform/
│   ├── karpenter/                # NodePool & EC2NodeClass manifests
│   ├── keda/                     # Sample workload & ScaledObject
│   ├── monitoring/               # kube-prometheus-stack values & alerts
│   └── policies/                 # Kyverno PSS Restricted policies & tests
├── simulation/
│   └── capacity_sim.py           # 24h bursty traffic FinOps & scaling simulation
└── .github/workflows/            # CI gates for OpenTofu, Trivy, kubeconform, Kyverno
```

## Community Modules (OpenTofu Registry)

| Domain | Registry Module | Version | Terragrunt Config |
| :--- | :--- | :--- | :--- |
| **AWS Organizations / OUs / Accounts** | `boldlink/organizations/aws` | `1.0.1` | `live/org/organization/`, `live/_envcommon/org-{ou,account}.hcl` |
| **Service Control Policies (SCPs)** | `cloudposse/service-control-policies/aws` | `0.16.0` | `live/_envcommon/org-scp.hcl` |
| **VPC, Flow Logs & Mock CGW** | `terraform-aws-modules/vpc/aws` | `6.9.0` | `live/_envcommon/vpc.hcl`, `live/accounts/network/vpc/` |
| **Transit Gateway & VPC Attachments** | `terraform-aws-modules/transit-gateway/aws` | `3.3.1` | `live/_envcommon/{transit-gateway,tgw-attachment}.hcl`, `live/accounts/network/transit-gateway/`, `live/accounts/workload-{dev,prod}/tgw-attachment/` |
| **Site-to-Site VPN (Mock Peer)** | `terraform-aws-modules/vpn-gateway/aws` | `4.0.1` | `live/_envcommon/vpn-gateway.hcl`, `live/accounts/network/vpn/` |
| **Amazon EKS & System Node Group** | `terraform-aws-modules/eks/aws` | `21.30.2` | `live/_envcommon/eks.hcl` (`vpc-cni`, `eks-pod-identity-agent` `before_compute`) |
| **EKS Post-Compute Addons** | Local `modules/eks-addons` (`aws_eks_addon` + `for_each`) | — | `live/_envcommon/eks-addons.hcl` (`coredns`, `kube-proxy`) |
| **Karpenter IAM / SQS / Pod Identity** | `terraform-aws-modules/eks/aws//modules/karpenter` | `21.30.2` | `live/_envcommon/karpenter.hcl` |

## Quickstart (Offline Validation)

```bash
# Format and validate Terragrunt HCL + OpenTofu community modules
terragrunt --working-dir live hcl format --check
terragrunt --working-dir live hcl validate
TG_OFFLINE=true terragrunt --working-dir live run --all --non-interactive -- validate

# Static security & compliance scan
trivy config --exit-code 1 --severity HIGH,CRITICAL --skip-files platform/policies/test-resources.yaml --skip-dirs '**/.terragrunt-cache' .

# Kubernetes schema & policy validation
kubeconform -strict -ignore-missing-schemas platform/karpenter platform/keda platform/policies
kyverno test platform/policies

# Run FinOps & autoscaling capacity simulation
python3 -m venv .venv && .venv/bin/python simulation/capacity_sim.py
```

## Wave-Based Orchestration (Ansible Local & GitHub Actions Reference)

To avoid cold-start `sts:AssumeRole` failures against member accounts that do not exist yet and EKS addon timeouts before cluster readiness, deployments are orchestrated in 4 waves with explicit readiness gates:

1. **Wave 0 (`live/org`)**: AWS Organizations, OUs, member accounts, and SCPs.
2. **Gate 0 → 1**: Reads each member account ID from `live/org/accounts/*` and polls `aws sts assume-role` with retry/backoff until `OrganizationAccountAccessRole` is assumable.
3. **Wave 1 (`network` & VPCs)**: Member VPCs, Transit Gateway, and Site-to-Site VPN.
4. **Wave 2 (`tgw-attachment` & `eks`)**: TGW VPC attachments and EKS control planes + `system` node groups (keeping only `before_compute` addons: `vpc-cni` and `eks-pod-identity-agent`).
5. **Gate 2 → 3**: Polls `aws eks describe-cluster` until each cluster reports `ACTIVE`.
6. **Wave 3 (`eks-addons` → `karpenter`)**: External post-compute addons (`coredns`, `kube-proxy` via `aws_eks_addon` + `for_each`) followed by Karpenter.

```bash
# Bootstrap and harden all 6 S3 remote state buckets before first AWS apply
ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/bootstrap-state-buckets.yml

# Local orchestrated apply against Floci (local state)
floci start && floci wait
eval "$(floci env)"
ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/deploy-waves.yml \
  -e tg_floci=true -e tg_offline=true -e tg_auto_approve=true

# Run specific waves or dry-run plan against AWS
ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/deploy-waves.yml \
  -e tg_action=apply --tags wave0,gate_accounts,wave1
```

### Runbook: Floci with remote S3 state (`tg_floci=true`, `tg_offline=false`)

Provisions the full blueprint in Floci keeping OpenTofu state in Floci's S3 buckets (closest to the real AWS flow). Validated end-to-end: bootstrap `failed=0`, waves `ok=17 changed=5 failed=0`.

```bash
# 0. Prerequisites: docker, floci, ansible, terragrunt, tofu, aws CLI
#    If Docker Desktop is stopped (no sudo required):
systemctl --user start docker-desktop && docker info >/dev/null

# 1. Start Floci and load local endpoint/dummy credentials
floci start && floci wait
eval "$(floci env)"

# 2. Create and harden the 6 S3 state buckets inside Floci (idempotent, ~1 min)
ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/bootstrap-state-buckets.yml \
  -e tg_floci=true

# 3. Apply waves 0-3 with remote state (~5 min)
ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/deploy-waves.yml \
  -e tg_floci=true -e tg_offline=false -e tg_auto_approve=true

# 4. Verify state landed in Floci S3 (and no local state was written)
aws s3 ls s3://enterprise-blueprint-tfstate-workload-dev-us-east-1 --recursive
find live -name '.terraform.offline.tfstate*'   # expected: empty

# 5. Tear down
floci reset --yes
```

Notes:
- Bootstrap (step 2) must run before step 3, otherwise `terragrunt init` fails on the missing S3 bucket.
- Clusters live in member accounts, so `aws eks list-clusters` against the management identity returns empty; rely on the `Gate 2->3` task (assumes the member role) instead.
- `tg_offline=false` with `tg_floci=true` selects the Floci S3 backend in `live/root.hcl` (`endpoints.s3/sts = AWS_ENDPOINT_URL`).

A matching reference GitHub Actions workflow with chained OIDC jobs is documented in [.github/workflows/deploy-waves.yml](.github/workflows/deploy-waves.yml) (`workflow_dispatch` only).

## Local Testing with Floci

Run the full OpenTofu + Terragrunt blueprint locally against [Floci](https://floci.io/) without real AWS credentials:

```bash
# 1. Start Floci and load local endpoint/dummy credentials
floci start && floci wait
eval "$(floci env)"

# 2. Plan and apply all stacks using local state (fast, no S3 bootstrap needed)
TG_FLOCI=true TG_OFFLINE=true terragrunt --working-dir live run --all --non-interactive -- plan
TG_FLOCI=true TG_OFFLINE=true terragrunt --working-dir live run --all --non-interactive -- apply -auto-approve

# 3. (Optional) Test remote S3 + DynamoDB state backend inside Floci
TG_FLOCI=true terragrunt --working-dir live run --all --non-interactive -- backend bootstrap
TG_FLOCI=true terragrunt --working-dir live run --all --non-interactive -- init -reconfigure
TG_FLOCI=true terragrunt --working-dir live run --all --non-interactive -- apply -auto-approve

# 4. Reset Floci state when finished
floci reset --yes
find live -name '.terraform.offline.tfstate*' -delete
```

When `TG_FLOCI=true`:
- `live/root.hcl` enables `s3_use_path_style`, `skip_credentials_validation`, and `skip_metadata_api_check` on the AWS provider and routes the `s3` backend (`s3`, `dynamodb`, `sts`) to `AWS_ENDPOINT_URL` (default `http://localhost:4566`, or `http://localhost.floci.io:4566` via `floci env` for virtual-hosted S3 bucket checks).
- `live/_envcommon/eks.hcl` pins `kubernetes_version = "1.32"` (Floci's EKS add-on version catalog covers `1.28`–`1.32`, whereas real AWS uses `"1.37"`), sets `use_latest_ami_release_version = false` (Floci seeds `.../recommended/image_id` SSM parameters rather than `.../recommended/release_version`) and `dataplane_wait_duration = "90s"` so the cluster reaches `ACTIVE` before `coredns` and `kube-proxy` add-ons are created. If Floci's container-backed `k3s` boot takes longer on parallel `dev` + `prod` applies (or fails nested cgroups), re-run `apply` once `aws eks describe-cluster` reports `ACTIVE` or run Floci with `FLOCI_SERVICES_EKS_MOCK=true`.
- `live/accounts/network/vpc/terragrunt.hcl` and `live/_envcommon/vpn-gateway.hcl` skip the mock Customer Gateway (`customer_gateways = {}`) and Site-to-Site VPN connection (`create_vpn_connection = false`) because Floci does not model Site-to-Site VPN connections (and Floci `<= 2.2.0` does not implement `CreateCustomerGateway`).
- `live/_envcommon/tgw-attachment.hcl` skips cross-account Transit Gateway VPC attachments (`vpc_attachments = {}`) because Floci isolates EC2 Transit Gateways per account ID and does not resolve RAM resource shares across accounts.

## Impact

Simulated 24-hour bursty traffic comparison in `simulation/capacity_sim.py` demonstrates **~40%+ idle compute capacity reduction** and **sub-minute autoscaling response** compared to static over-provisioned node groups.
