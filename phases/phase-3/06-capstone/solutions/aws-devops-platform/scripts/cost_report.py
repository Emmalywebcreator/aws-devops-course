#!/usr/bin/env python3
"""cost_report.py: what has this platform cost, and is anything still billing? (3.6)

    python3 scripts/cost_report.py                       # cost by env and by phase tag, this month so far
    python3 scripts/cost_report.py --from 2026-11-01     # ...from a date (the first of a month is cheapest to read)
    python3 scripts/cost_report.py --leftovers           # what still exists that could bill

Cost mode reads Cost Explorer (2 requests, about USD 0.01 each). It groups by the cost allocation tags 2.9
activated: "env$dev" is everything tagged env=dev, "env$" (untagged) is everything without an env tag.
Exit 0, or 2 if an AWS call failed.

Leftovers mode answers "is anything still billing?" two ways, because each one alone misses things (2.9):
  1. by tag: everything tagged course=aws-devops-platform in AWS_REGION, except the long-lived bootstrap
     (phase=1) and deregistered task definitions (they cost nothing);
  2. directly, in EVERY region: instances, Elastic IPs, public IPv4 addresses on network interfaces, NAT
     Gateways, unattached volumes, load balancers (including Classic ones, which EKS creates), EKS and ECS
     clusters, and dashboards (they can't be tagged, 2.8).
Kept on purpose, and listed with their price, not counted: bootstrap, and Route 53 hosted zones (3.6's HTTPS track).
Exit 0 = nothing billing apart from what's kept · 1 = something is left (listed) · 2 = couldn't check.

Uses the AWS CLI through subprocess (like check_tags.py), so it needs no Python packages.
"""
import argparse
import json
import os
import subprocess
import sys
from collections import defaultdict
from datetime import date


class AwsError(Exception):
    pass


def aws(*args: str, region: str | None = None):
    """Run one AWS CLI command and return its JSON output (None for empty output)."""
    cmd = ["aws", *args, "--output", "json"]
    if region:
        cmd += ["--region", region]
    try:
        out = subprocess.run(cmd, check=True, capture_output=True, text=True).stdout
    except FileNotFoundError as e:
        raise AwsError("the aws CLI isn't installed or isn't on PATH") from e
    except subprocess.CalledProcessError as e:
        raise AwsError(e.stderr.strip() or f"aws {' '.join(args[:2])} failed") from e
    return json.loads(out) if out.strip() else None


# ---------------------------------------------------------------------------------------------- cost mode
def default_start(today: date) -> str:
    """The first day of this month. On the 1st there's nothing yet this month, so use last month."""
    if today.day == 1:
        last = date(today.year - 1, 12, 1) if today.month == 1 else date(today.year, today.month - 1, 1)
        return last.isoformat()
    return today.replace(day=1).isoformat()


def cost_by_tag(key: str, start: str, end: str) -> dict:
    """USD per value of one tag key, summed over every month in [start, end).

    Cost Explorer answers in pages (the CLI doesn't page it for us): follow NextPageToken. Each page is a request.
    """
    totals: dict = defaultdict(float)
    token = None
    while True:
        args = ["ce", "get-cost-and-usage", "--time-period", f"Start={start},End={end}",
                "--granularity", "MONTHLY", "--metrics", "UnblendedCost", "--group-by", f"Type=TAG,Key={key}"]
        if token:
            args += ["--next-page-token", token]
        answer = aws(*args, region="us-east-1") or {}
        for period in answer.get("ResultsByTime", []):
            for group in period.get("Groups", []):
                totals[group["Keys"][0]] += float(group["Metrics"]["UnblendedCost"]["Amount"])
        token = answer.get("NextPageToken")
        if not token:
            return dict(totals)


def print_costs(key: str, totals: dict) -> None:
    print(f"\nCost by {key} tag")
    if not totals:
        print("  no cost groups: are the cost allocation tags active (2.9)?")
        return
    for name, usd in sorted(totals.items(), key=lambda kv: -kv[1]):
        label = f"{name} (untagged)" if name.endswith("$") else name
        print(f"  {label:<30} USD {usd:8.2f}")
    print(f"  {'TOTAL':<30} USD {sum(totals.values()):8.2f}")


def cost_mode(start: str, end: str) -> int:
    print(f"Costs from {start} up to (not including) {end}. The current month is an estimate.")
    for key in ("env", "phase"):
        print_costs(key, cost_by_tag(key, start, end))
    return 0


# ----------------------------------------------------------------------------------------- leftovers mode
def tagged_leftovers(region: str) -> list[str]:
    """Course resources still tagged in this region, except bootstrap (phase=1) and task definitions."""
    arns = aws("resourcegroupstaggingapi", "get-resources",
               "--tag-filters", "Key=course,Values=aws-devops-platform",
               "--query", "ResourceTagMappingList[].{arn:ResourceARN,tags:Tags}", region=region) or []
    left = []
    for item in arns:
        tags = {t["Key"]: t["Value"] for t in item.get("tags") or []}
        if tags.get("phase") == "1":
            continue  # bootstrap: kept on purpose (Phase 2 contract §2)
        if ":task-definition/" in item["arn"]:
            continue  # a task definition runs nothing and costs nothing
        left.append(f"{region} tagged env={tags.get('env', '-')} {item['arn']}")
    return left


# (label, command, query) for each kind of resource that bills while idle
DIRECT_CHECKS = [
    ("instance", ["ec2", "describe-instances", "--filters",
                  "Name=instance-state-name,Values=pending,running,stopping,stopped"],
     "Reservations[].Instances[].InstanceId"),
    ("elastic-ip", ["ec2", "describe-addresses"], "Addresses[].PublicIp"),
    ("nat", ["ec2", "describe-nat-gateways", "--filter", "Name=state,Values=pending,available"],
     "NatGateways[].NatGatewayId"),
    ("unattached-volume", ["ec2", "describe-volumes", "--filters", "Name=status,Values=available"],
     "Volumes[].VolumeId"),
    ("load-balancer", ["elbv2", "describe-load-balancers"], "LoadBalancers[].LoadBalancerName"),
    ("classic-load-balancer", ["elb", "describe-load-balancers"], "LoadBalancerDescriptions[].LoadBalancerName"),
    ("eks-cluster", ["eks", "list-clusters"], "clusters"),
    ("ecs-cluster", ["ecs", "list-clusters"], "clusterArns"),
    # Any public IPv4 address in use, Elastic or auto-assigned (USD 0.005/h each): a task or load balancer left running.
    ("public-ipv4", ["ec2", "describe-network-interfaces"], "NetworkInterfaces[?Association.PublicIp].NetworkInterfaceId"),
]


# Dashboards are listed account-wide, whatever the region: ask once, in the home region.
HOME_CHECKS = [
    ("dashboard", ["cloudwatch", "list-dashboards"], "DashboardEntries[].DashboardName"),
]


def kept_on_purpose() -> list[str]:
    """Things that bill a little and are meant to stay: listed so 'nothing left' is never a false claim."""
    zones = aws("route53", "list-hosted-zones", "--query", "HostedZones[].Name") or []
    return [f"hosted zone {z} (USD 0.50/month; delete it when you're done with the domain, 3.6 section 9)" for z in zones]


def direct_leftovers(regions: list[str], home_region: str) -> list[str]:
    left = []
    for region in regions:
        for label, cmd, query in DIRECT_CHECKS:
            for found in aws(*cmd, "--query", query, region=region) or []:
                left.append(f"{region} {label} {found}")
    for label, cmd, query in HOME_CHECKS:
        for found in aws(*cmd, "--query", query, region=home_region) or []:
            left.append(f"{home_region} {label} {found}")
    return left


def leftovers_mode(home_region: str) -> int:
    regions = aws("ec2", "describe-regions", "--query", "Regions[].RegionName", region=home_region) or []
    left = tagged_leftovers(home_region) + direct_leftovers(sorted(regions), home_region)
    kept = kept_on_purpose()
    for line in kept:
        print(f"cost_report: kept on purpose: {line}")
    if not left:
        print(f"cost_report: nothing left that bills, in {len(regions)} regions (bootstrap kept on purpose"
              f"{', and the hosted zone(s) above' if kept else ''})")
        return 0
    print(f"cost_report: {len(left)} thing(s) still there:")
    for line in left:
        print(f"  {line}")
    print("The tag list lags behind deletes by a few minutes; direct checks don't. Direct checks decide.")
    return 1


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Cost by tag, or what's still billing.")
    parser.add_argument("--leftovers", action="store_true", help="list what still exists that could bill")
    parser.add_argument("--from", dest="start", help="first day to count (YYYY-MM-DD); default: this month")
    parser.add_argument("--to", dest="end", help="day after the last one to count; default: today")
    args = parser.parse_args(argv)
    try:
        if args.leftovers:
            return leftovers_mode(os.environ.get("AWS_REGION", "us-east-1"))
        today = date.today()
        return cost_mode(args.start or default_start(today), args.end or today.isoformat())
    except AwsError as e:
        print(f"cost_report: an AWS call failed (logged in?): {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
