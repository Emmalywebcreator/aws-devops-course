#!/usr/bin/env python3
"""check_tags.py: list the resources still present that are tagged course=aws-devops-platform and env=<env>.

    python3 scripts/check_tags.py dev        # exit 0 = nothing left; exit 1 = something is still there

Uses the AWS CLI (already installed and logged in) through subprocess, so it needs no Python packages.
It asks the Resource Groups Tagging API in one region (AWS_REGION, default us-east-1). That API can keep
listing a just-deleted resource for a few minutes: if so, wait and run it again.
"""
import json
import os
import subprocess
import sys


def ecs_status(arn: str, region: str) -> str:
    """Status of an ECS task definition, cluster or service ARN.

    Returns the status AWS reports (ACTIVE, DRAINING, INACTIVE, DELETE_IN_PROGRESS, …), "GONE" when AWS
    says it doesn't exist, or "ERROR" when the lookup itself failed (expired session, throttling …).
    """
    if ":task-definition/" in arn:
        cmd = ["aws", "ecs", "describe-task-definition", "--task-definition", arn, "--query", "taskDefinition.status"]
    elif ":cluster/" in arn:
        cmd = ["aws", "ecs", "describe-clusters", "--clusters", arn, "--query", "clusters[0].status"]
    elif ":service/" in arn:
        cluster = arn.split("/")[-2]
        cmd = ["aws", "ecs", "describe-services", "--cluster", cluster, "--services", arn, "--query", "services[0].status"]
    else:
        return "ACTIVE"
    r = subprocess.run(cmd + ["--region", region, "--output", "text"], capture_output=True, text=True)
    out = r.stdout.strip()
    if r.returncode != 0:
        # a fully deleted task definition can't be described any more
        return "GONE" if "Unable to describe task definition" in r.stderr else "ERROR"
    return "GONE" if out in ("", "None") else out  # clusters/services: AWS reports a missing one as a "failure"


# Only these mean "deleted, or on its way out, and costs nothing". ACTIVE, DRAINING (a service still
# stopping its tasks) or anything else counts as still there.
FINISHED = {"INACTIVE", "DELETE_IN_PROGRESS", "GONE"}


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: check_tags.py <env>", file=sys.stderr)
        return 2
    env = sys.argv[1]
    region = os.environ.get("AWS_REGION", "us-east-1")
    cmd = [
        "aws", "resourcegroupstaggingapi", "get-resources", "--region", region,
        "--tag-filters", "Key=course,Values=aws-devops-platform", f"Key=env,Values={env}",
        "--query", "ResourceTagMappingList[].ResourceARN", "--output", "json",
    ]
    try:
        out = subprocess.run(cmd, check=True, capture_output=True, text=True).stdout
    except FileNotFoundError:
        print("check_tags: the aws CLI isn't installed or isn't on PATH", file=sys.stderr)
        return 2
    except subprocess.CalledProcessError as e:
        print(f"check_tags: the AWS call failed (logged in?):\n{e.stderr.strip()}", file=sys.stderr)
        return 2

    arns = json.loads(out) or []

    # Deleted ECS things linger for a while: a deregistered task definition stays INACTIVE (with its tags), and a
    # deleted cluster or service shows as INACTIVE before it disappears. They run and cost nothing, so they're
    # reported but not counted. A DRAINING service (still stopping tasks) IS counted.
    ignored = []
    for a in [a for a in arns if ":ecs:" in a]:
        status = ecs_status(a, region)
        if status == "ERROR":
            print(f"check_tags: couldn't check {a} (logged in?); not saying it's gone", file=sys.stderr)
            return 2
        if status in FINISHED:
            ignored.append(a)
    arns = [a for a in arns if a not in ignored]
    for a in ignored:
        print(f"check_tags: ignoring {a} (deleted ECS resource, still listed: no cost)")

    if not arns:
        print(f"check_tags: nothing tagged env={env} left in {region}")
        return 0
    print(f"check_tags: {len(arns)} resource(s) tagged env={env} still in {region}:")
    for arn in sorted(arns):
        print(f"  {arn}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
