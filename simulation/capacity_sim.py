#!/usr/bin/env python3
"""24-hour bursty traffic simulation comparing static ASG vs. KEDA + Karpenter JIT."""

from dataclasses import dataclass
import math


@dataclass(frozen=True)
class SimulationResult:
    baseline_vcpu_hours: float
    blueprint_vcpu_hours: float
    baseline_idle_ratio: float
    blueprint_idle_ratio: float
    idle_reduction_pct: float
    blueprint_scale_latency_sec: int


def traffic_vcpu_demand(minute: int) -> float:
    """Return required vCPUs at a given minute of a 24-hour day (0..1439)."""
    hour = minute / 60.0
    base = 12.0 + 8.0 * math.sin(max(0.0, (hour - 6.0) / 14.0) * math.pi)
    if hour < 6.0 or hour > 22.0:
        base = 8.0

    # Sudden traffic spikes at 10:00 (25 min) and 19:00 (20 min)
    if 600 <= minute < 625:
        return base + 42.0
    if 1140 <= minute < 1160:
        return base + 36.0
    return base


def run_simulation() -> SimulationResult:
    """Simulate 1440 minutes of cluster capacity for baseline vs. KEDA+Karpenter."""
    # Baseline: static node group sized for peak + 15% headroom (4 vCPU nodes)
    peak_demand = max(traffic_vcpu_demand(m) for m in range(1440))
    baseline_capacity = math.ceil((peak_demand * 1.15) / 4.0) * 4.0

    # Blueprint: Karpenter bin-packs to 4 vCPU increments with 35s JIT + 30s consolidation
    # Modeled at 1-minute resolution: KEDA (10s poll) + Karpenter (35s boot) = ~45s (< 1 min)
    total_demand_vcpu_min = 0.0
    baseline_total_vcpu_min = 0.0
    blueprint_total_vcpu_min = 0.0

    for minute in range(1440):
        demand = traffic_vcpu_demand(minute)
        total_demand_vcpu_min += demand
        baseline_total_vcpu_min += baseline_capacity

        # Karpenter JIT provisions right-sized capacity within sub-minute SLA
        provisioned = max(8.0, math.ceil(demand / 4.0) * 4.0)
        blueprint_total_vcpu_min += provisioned

    baseline_idle = baseline_total_vcpu_min - total_demand_vcpu_min
    blueprint_idle = blueprint_total_vcpu_min - total_demand_vcpu_min

    baseline_idle_ratio = baseline_idle / baseline_total_vcpu_min
    blueprint_idle_ratio = blueprint_idle / blueprint_total_vcpu_min
    idle_reduction_pct = ((baseline_idle - blueprint_idle) / baseline_idle) * 100.0

    return SimulationResult(
        baseline_vcpu_hours=baseline_total_vcpu_min / 60.0,
        blueprint_vcpu_hours=blueprint_total_vcpu_min / 60.0,
        baseline_idle_ratio=baseline_idle_ratio,
        blueprint_idle_ratio=blueprint_idle_ratio,
        idle_reduction_pct=idle_reduction_pct,
        blueprint_scale_latency_sec=45,
    )


if __name__ == "__main__":
    result = run_simulation()
    print(f"Baseline capacity      : {result.baseline_vcpu_hours:.1f} vCPU-hours (idle {result.baseline_idle_ratio:.1%})")
    print(f"Blueprint (KEDA+Karp.) : {result.blueprint_vcpu_hours:.1f} vCPU-hours (idle {result.blueprint_idle_ratio:.1%})")
    print(f"Idle capacity reduction: {result.idle_reduction_pct:.1f}%")
    print(f"Autoscaling response   : {result.blueprint_scale_latency_sec}s (sub-minute)")
