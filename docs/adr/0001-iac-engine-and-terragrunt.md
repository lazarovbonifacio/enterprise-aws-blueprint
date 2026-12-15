# ADR-0001: OpenTofu and Terragrunt DRY Pattern

## Status
Accepted

## Context
Monolithic Terraform repositories duplicate backend and provider blocks across accounts and environments, increasing drift and maintenance overhead. Additionally, HashiCorp Terraform post-v1.5.5 moved to the BSL 1.1 license.

## Decision
Standardize on **OpenTofu (`>= 1.8`, MPL 2.0)** paired with **Terragrunt (`>= 0.68`)** using a root `live/root.hcl` and shared `live/_envcommon/` definitions consuming pinned community modules via `tfr:///` (no local wrapper modules under `modules/`).

## Consequences
- Open-source, CNCF/Linux Foundation-aligned IaC toolchain.
- Zero duplication of remote state (`S3` + native lockfile), provider configuration, or boilerplate module code across the 6 AWS accounts.
- Requires Terragrunt knowledge for contributors running `run --all` workflows.
