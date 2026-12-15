# ADR-0003: Amazon EKS with Karpenter JIT and KEDA Autoscaling

## Status
Accepted

## Context
Static EC2 Auto Scaling Groups and Kubernetes Cluster Autoscaler (CA) rely on pre-defined instance groups and slow ASG scaling loops, causing either over-provisioned idle capacity or slow response during traffic spikes.

## Decision
- Use **Karpenter** for Just-in-Time (JIT) EC2 node provisioning directly via EC2 Fleet API, enabling Spot/On-Demand diversification, `amd64`/`arm64` Graviton selection, and `WhenEmptyOrUnderutilized` consolidation.
- Use **KEDA** (`ScaledObject`) driven by Prometheus metrics for event-driven pod scaling (including scale-to-zero for async/dev workloads).

## Consequences
- Sub-minute node provisioning during sudden spikes.
- ~40%+ reduction in idle compute capacity compared to static node groups.
- Requires a small, tainted `system` managed node group for CoreDNS, Karpenter, KEDA, and Prometheus.
