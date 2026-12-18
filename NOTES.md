# Enterprise AWS Blueprint

## Context

### Challenge

Monolithic AWS accounts, fragmented network connectivity, and manual multi-account provisioning across environments.

### Architecture

Multi-account topology via AWS Organizations and modular OpenTofu/Terragrunt DRY patterns, hub-and-spoke Transit Gateway + VPN networking, and Amazon EKS clusters with Managed Node Groups and native EKS addons.

## Tasks

- [x] deploy a transit gateway and a VPN (mock)
- [x] scope repository strictly to AWS infrastructure + Amazon EKS (Kubernetes platform moved out of scope)

## Commands

- `terragrunt --working-dir live run --all --no-interactive --filter ./accounts/*/vpc --filter ./accounts/network/transit-gateway --filter ./accounts/network/vpn -- apply -auto-approve`
