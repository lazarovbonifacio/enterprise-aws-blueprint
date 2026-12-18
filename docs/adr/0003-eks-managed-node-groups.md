# ADR-0003: Amazon EKS with Managed Node Groups and Native EKS Addons

## Status
Accepted (replaces earlier in-cluster autoscaling scope)

## Context
Keeping this repository focused on AWS cloud foundation and infrastructure provisioning requires a clean boundary between AWS control-plane/compute infrastructure and in-cluster Kubernetes workloads, controllers, CRDs, and admission policies.

## Decision
- Provision **Amazon EKS** clusters (`live/_envcommon/eks.hcl`) with KMS envelope encryption for Secrets, private API server endpoint access (`endpoint_private_access = true`, `endpoint_public_access = false`), and all 5 control-plane CloudWatch log types enabled.
- Use **EKS Managed Node Groups** (`default`) running `AL2023_x86_64_STANDARD` in private subnets with IMDSv2 enforced (`http_tokens = "required"`), encrypted EBS volumes, and no restrictive system-only taints so standard workloads can schedule out of the box.
- Manage AWS-native **EKS Addons** with a hybrid split:
  - `before_compute` bootstrap addons (`vpc-cni`, `eks-pod-identity-agent`) inside `live/_envcommon/eks.hcl`.
  - Post-compute addons (`coredns`, `kube-proxy`) externally via `modules/eks-addons` (`aws_eks_addon` + `for_each`) in Wave 3 after clusters reach `ACTIVE`.
- Keep Kubernetes-level platform components (such as Karpenter controllers/CRDs, KEDA, Prometheus/Grafana, Kyverno policies, and Velero manifests) out of scope for a dedicated Kubernetes blueprint repository.

## Consequences
- Clear separation of responsibilities between AWS IaC and Kubernetes platform/workload management.
- Ready-to-use EKS clusters and managed compute capacity immediately after Wave 3 completes.
- Future Kubernetes platform repositories can layer controllers or custom policies onto these clusters without coupling them to AWS account/network provisioning.
