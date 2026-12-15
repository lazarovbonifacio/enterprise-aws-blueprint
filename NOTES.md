# Enterprise AWS Blueprint

## Context

### Challenge

Monolithic AWS accounts, uncontrolled EC2 compute expenditure, and slow cluster autoscaling during sudden traffic spikes.

### Architecture

Multi-account topology via AWS Organizations and modular Terraform/Terragrunt DRY patterns, Amazon EKS with Karpenter JIT node provisioning, KEDA event-driven scaling, and Prometheus telemetry.

### Impact

Reduced simulated idle compute capacity by up to 40% with sub-minute autoscaling response.

## Tasks

- [x] deploy a transit gateway and a VPN (mock)

## Commands

- `terragrunt --working-dir live run --all --no-interactive --filter ./accounts/*/vpc --filter ./accounts/network/transit-gateway --filter ./accounts/network/vpn -- apply -auto-approve`
