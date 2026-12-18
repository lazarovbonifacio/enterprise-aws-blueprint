# Enterprise AWS Blueprint

Production-grade, DRY Infrastructure-as-Code (OpenTofu + Terragrunt) blueprint for multi-account AWS Organizations, hub-and-spoke networking, and Amazon EKS clusters with Managed Node Groups and native EKS addons.

## Architecture

- **Multi-Account AWS Organizations**: 6-account layout (`management`, `security`, `shared-services`, `network`, `workload-dev`, `workload-prod`) with Organizational Units (OUs), Service Control Policies (SCPs) enforcing IMDSv2, region boundaries, root lock, and CloudTrail protection, and automatic cross-account `assume_role` isolation in `live/root.hcl`.
- **DRY OpenTofu + Terragrunt**: Hierarchical `live/root.hcl` and `live/_envcommon/` patterns eliminating state and provider boilerplate across accounts and environments. Member stacks under `live/accounts/<account>/*` dynamically resolve their target Account ID from `live/org/accounts/<account>` (no hardcoded IDs), assume `OrganizationAccountAccessRole` (overridable via `TG_ASSUME_ROLE_NAME`), enforce `allowed_account_ids`, and keep S3 remote state centralized in the `management` account. Optional overrides: `TG_ACCOUNT_ID_<ACCOUNT>` (e.g. `TG_ACCOUNT_ID_NETWORK`) and `TG_SKIP_ASSUME_ROLE=true`.
- **Hub-and-Spoke Networking**: Multi-AZ VPCs with Flow Logs, Transit Gateway shared across accounts via AWS RAM, and Site-to-Site VPN gateway in the `network` account.
- **Amazon EKS + Managed Node Groups**: Private-endpoint EKS control planes with KMS envelope encryption, CloudWatch control-plane logs, IMDSv2-enforced `default` Managed Node Groups (`AL2023_x86_64_STANDARD`), and hybrid EKS addons (`vpc-cni`, `eks-pod-identity-agent` `before_compute`; `coredns`, `kube-proxy` post-compute via `modules/eks-addons`).
- **Security & Compliance**: Trivy CIS config/secret scanning, KMS-encrypted S3 remote state buckets with public access block and TLS-only policies, and DR recovery procedures in `docs/dr-plan.md`.

```mermaid
flowchart TB
    Org["AWS Organizations (Management)"] --> Sec["Security OU (security)"]
    Org --> Infra["Infrastructure OU (network, shared-services)"]
    Org --> Work["Workloads OU (workload-dev, workload-prod)"]
    Infra --> Net["Transit Gateway + VPN + VPCs"]
    Net -->|"AWS RAM + Attachments"| EKS["Amazon EKS (Control Plane)"]
    Work --> EKS
    EKS --> Nodes["Managed Node Groups (IMDSv2 + Encrypted EBS)"]
    EKS --> Addons["Native EKS Addons (vpc-cni, coredns, kube-proxy)"]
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
│   ├── adr/                              # Architecture Decision Records
│   ├── architecture-diagram.html         # Visual AWS & EKS architecture diagram
│   ├── dr-plan.md                        # Disaster Recovery plan (RPO/RTO)
│   └── ia-project-framework/             # Tier 2 lifecycle state
├── modules/
│   └── eks-addons/                       # External post-compute EKS addons (aws_eks_addon + for_each)
├── live/
│   ├── root.hcl                          # Shared S3/locking backend & provider generation
│   ├── _envcommon/                       # DRY community & local module configs
│   │   ├── vpc.hcl                       # terraform-aws-modules/vpc/aws (6.9.0)
│   │   ├── transit-gateway.hcl           # terraform-aws-modules/transit-gateway/aws (3.3.1)
│   │   ├── tgw-attachment.hcl            # terraform-aws-modules/transit-gateway/aws (3.3.1)
│   │   ├── vpn-gateway.hcl               # terraform-aws-modules/vpn-gateway/aws (4.0.1)
│   │   ├── eks.hcl                       # terraform-aws-modules/eks/aws (21.30.2, before_compute addons + Managed Node Groups)
│   │   ├── eks-addons.hcl                # Local modules/eks-addons (coredns, kube-proxy)
│   │   ├── org-ou.hcl                    # boldlink/organizations/aws (1.0.1)
│   │   ├── org-account.hcl               # boldlink/organizations/aws (1.0.1)
│   │   └── org-scp.hcl                   # cloudposse/service-control-policies/aws (0.16.0)
│   ├── org/                              # Management account Organizations, OUs, accounts & SCPs
│   └── accounts/                         # 6-account environment stacks (network, workload-dev, workload-prod)
└── .github/workflows/                    # CI gates for OpenTofu/Terragrunt, Trivy, and wave deployment
```

## Community Modules (OpenTofu Registry)

| Domain | Registry Module | Version | Terragrunt Config |
| :--- | :--- | :--- | :--- |
| **AWS Organizations / OUs / Accounts** | `boldlink/organizations/aws` | `1.0.1` | `live/org/organization/`, `live/_envcommon/org-{ou,account}.hcl` |
| **Service Control Policies (SCPs)** | `cloudposse/service-control-policies/aws` | `0.16.0` | `live/_envcommon/org-scp.hcl` |
| **VPC, Flow Logs & Mock CGW** | `terraform-aws-modules/vpc/aws` | `6.9.0` | `live/_envcommon/vpc.hcl`, `live/accounts/network/vpc/` |
| **Transit Gateway & VPC Attachments** | `terraform-aws-modules/transit-gateway/aws` | `3.3.1` | `live/_envcommon/{transit-gateway,tgw-attachment}.hcl`, `live/accounts/network/transit-gateway/`, `live/accounts/workload-{dev,prod}/tgw-attachment/` |
| **Site-to-Site VPN (Mock Peer)** | `terraform-aws-modules/vpn-gateway/aws` | `4.0.1` | `live/_envcommon/vpn-gateway.hcl`, `live/accounts/network/vpn/` |
| **Amazon EKS & Managed Node Group** | `terraform-aws-modules/eks/aws` | `21.30.2` | `live/_envcommon/eks.hcl` (`vpc-cni`, `eks-pod-identity-agent` `before_compute`) |
| **EKS Post-Compute Addons** | Local `modules/eks-addons` (`aws_eks_addon` + `for_each`) | — | `live/_envcommon/eks-addons.hcl` (`coredns`, `kube-proxy`) |

## Validation

```bash
# Format and validate Terragrunt HCL + OpenTofu community modules
terragrunt --working-dir live hcl format --check
terragrunt --working-dir live hcl validate
TG_OFFLINE=true terragrunt --working-dir live run --all --non-interactive -- validate

# Static security & compliance scan
trivy config --exit-code 1 --severity HIGH,CRITICAL --skip-dirs '**/.terragrunt-cache' .

# Ansible playbook syntax check
ansible-playbook --syntax-check -i ansible/inventory/localhost.yml ansible/playbooks/deploy-waves.yml
```

## Runbooks

### Wave-Based Orchestration

To avoid cold-start `sts:AssumeRole` failures against member accounts that do not exist yet and EKS addon timeouts before cluster readiness, deployments are orchestrated in 4 waves with explicit readiness gates:

1. **Wave 0 (`live/org`)**: AWS Organizations, OUs, member accounts, and SCPs.
2. **Gate 0 → 1**: Reads each member account ID from `live/org/accounts/*` and polls `aws sts assume-role` with retry/backoff until `OrganizationAccountAccessRole` is assumable.
3. **Wave 1 (`network` & VPCs)**: Member VPCs, Transit Gateway, and Site-to-Site VPN.
4. **Wave 2 (`tgw-attachment` & `eks`)**: TGW VPC attachments and EKS control planes + `default` Managed Node Groups (keeping `before_compute` addons: `vpc-cni` and `eks-pod-identity-agent`).
5. **Gate 2 → 3**: Polls `aws eks describe-cluster` until each cluster reports `ACTIVE`.
6. **Wave 3 (`eks-addons`)**: External post-compute addons (`coredns`, `kube-proxy` via `aws_eks_addon` + `for_each`).

---

### Option 1 (Recommended): Floci + Remote S3 State

Provisions the full blueprint locally against [Floci](https://floci.io/) while storing OpenTofu state in Floci's S3 buckets (`tg_floci=true`, `tg_offline=false`). This is the closest local simulation of the real AWS workflow.

**Prerequisites:** `docker`, `floci`, `ansible-playbook`, `tofu`, `terragrunt`, and `aws` CLI installed.

```bash
# 1. Start Floci and load local endpoint/dummy credentials
floci start && floci wait
eval "$(floci env)"

# 2. Create and harden the 6 S3 state buckets inside Floci (idempotent, ~1 min)
ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/bootstrap-state-buckets.yml \
  -e tg_floci=true

# 3. Apply waves 0-3 with remote S3 state (~5 min)
ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/deploy-waves.yml \
  -e tg_floci=true -e tg_offline=false -e tg_auto_approve=true

# 4. Verifications
# 4.1 Verify state landed in Floci S3 (and no local state was written)
aws s3 ls s3://enterprise-blueprint-tfstate-workload-dev-us-east-1 --recursive
find live -name '.terraform.offline.tfstate*'   # expected: empty
# 4.2 List create account ids
aws organizations list-accounts \
  --query 'Accounts[].{Name:Name,Id:Id,Status:Status}' \
  --output table


# 5. Tear down when finished
floci reset --yes
```

**Notes:**

- Step 2 (bucket bootstrap) must run before step 3; otherwise `terragrunt init` fails on missing S3 buckets.
- Clusters live in member accounts, so `aws eks list-clusters` against the management identity returns empty; rely on `Gate 2 → 3` (which assumes the member role) instead.
- `tg_offline=false` with `tg_floci=true` selects the Floci S3 backend in `live/root.hcl` (`endpoints.s3/sts = AWS_ENDPOINT_URL`).

---

### Option 2: Floci + Local State

Fastest local feedback loop against Floci without bootstrapping S3 state buckets (`tg_floci=true`, `tg_offline=true`). Useful for rapid iteration on HCL/module changes.

```bash
# 1. Start Floci and load local endpoint/dummy credentials
floci start && floci wait
eval "$(floci env)"

# 2. Apply waves 0-3 via Ansible with local state
ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/deploy-waves.yml \
  -e tg_floci=true -e tg_offline=true -e tg_auto_approve=true

# (Alternative) Run Terragrunt directly without Ansible wave gates
# TG_FLOCI=true TG_OFFLINE=true terragrunt --working-dir live run --all --non-interactive -- plan
# TG_FLOCI=true TG_OFFLINE=true terragrunt --working-dir live run --all --non-interactive -- apply -auto-approve

# 3. Tear down and clean up local state files
floci reset --yes
find live -name '.terraform.offline.tfstate*' -delete
```

---

### Option 3: Real AWS Environment

Deploys the full multi-account blueprint into AWS (`tg_floci=false`, `tg_offline=false`) using centralized S3 remote state in the `management` account and cross-account `sts:AssumeRole`.

**Prerequisites:**

- Authenticated AWS credentials for the **management** account (`aws sts get-caller-identity` succeeds and `AWS_ENDPOINT_URL` is unset).
- Permissions to manage AWS Organizations, OUs, accounts, SCPs, S3 state buckets, and assume `OrganizationAccountAccessRole` (or custom `TG_ASSUME_ROLE_NAME`) in member accounts.

```bash
# 1. Confirm active AWS identity (must be the management account, no Floci endpoint)
unset AWS_ENDPOINT_URL
aws sts get-caller-identity

# 2. Bootstrap and harden all 6 S3 remote state buckets in the management account
ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/bootstrap-state-buckets.yml
# Optional: enable SSE-KMS encryption instead of AES256
# ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/bootstrap-state-buckets.yml \
#   -e state_kms_key_id=alias/opentofu-state

# 3. Dry-run plan across all waves before applying
ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/deploy-waves.yml \
  -e tg_action=plan

# 4. Apply all waves (interactive approval by default; pass -e tg_auto_approve=true for non-interactive)
ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/deploy-waves.yml \
  -e tg_action=apply

# (Optional) Apply specific waves only
# ansible-playbook -i ansible/inventory/localhost.yml ansible/playbooks/deploy-waves.yml \
#   -e tg_action=apply --tags wave0,gate_accounts,wave1
```

**Production CI/CD (Recommended for AWS):** For staging and production environments, prefer running wave deployments via CI/CD instead of a local terminal. A reference GitHub Actions workflow with chained OIDC jobs is available in [.github/workflows/deploy-waves.yml](.github/workflows/deploy-waves.yml) (`workflow_dispatch`).

---

### Floci Emulator Behavior (`TG_FLOCI=true`)

When `TG_FLOCI=true`:

- `live/root.hcl` enables `s3_use_path_style`, `skip_credentials_validation`, and `skip_metadata_api_check` on the AWS provider and routes the `s3` backend (`s3`, `dynamodb`, `sts`) to `AWS_ENDPOINT_URL` (default `http://localhost:4566`, or `http://localhost.floci.io:4566` via `floci env` for virtual-hosted S3 bucket checks).
- `live/_envcommon/eks.hcl` pins `kubernetes_version = "1.32"` (Floci's EKS add-on version catalog covers `1.28`–`1.32`, whereas real AWS uses `"1.37"`), sets `use_latest_ami_release_version = false` (Floci seeds `.../recommended/image_id` SSM parameters rather than `.../recommended/release_version`) and `dataplane_wait_duration = "90s"` so the cluster reaches `ACTIVE` before `coredns` and `kube-proxy` add-ons are created. If Floci's container-backed `k3s` boot takes longer on parallel `dev` + `prod` applies (or fails nested cgroups), re-run `apply` once `aws eks describe-cluster` reports `ACTIVE` or run Floci with `FLOCI_SERVICES_EKS_MOCK=true`.
- `live/accounts/network/vpc/terragrunt.hcl` and `live/_envcommon/vpn-gateway.hcl` skip the mock Customer Gateway (`customer_gateways = {}`) and Site-to-Site VPN connection (`create_vpn_connection = false`) because Floci does not model Site-to-Site VPN connections (and Floci `<= 2.2.0` does not implement `CreateCustomerGateway`).
- `live/_envcommon/tgw-attachment.hcl` skips cross-account Transit Gateway VPC attachments (`vpc_attachments = {}`) because Floci isolates EC2 Transit Gateways per account ID and does not resolve RAM resource shares across accounts.
