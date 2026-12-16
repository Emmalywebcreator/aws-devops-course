#!/usr/bin/env python3
"""error_budget.py: is there error budget left? (3.3)

    python3 scripts/error_budget.py <env> [days] [slo]      e.g.  python3 scripts/error_budget.py dev 7 0.995

Reads the last <days> days (default 7) of orders-<env>-alb's request and 5xx counts and compares the errors with
what the SLO allows (default 0.995, docs/slo.md).
Exit 0 = budget left · 1 = budget spent · 2 = couldn't measure (env down, no traffic, AWS error).

"Couldn't measure" never counts as "fine": a gate that passes when it can't see anything isn't a gate.
Uses the AWS CLI through subprocess (like check_tags.py), so it needs no Python packages.
It counts only the load balancer that exists NOW: if the env was rebuilt during the window, older traffic
went through a different load balancer and isn't counted.
"""
import json
import subprocess
import sys
from datetime import datetime, timedelta, timezone


def aws(*args: str) -> str:
    return subprocess.run(["aws", *args, "--output", "json"], check=True, capture_output=True, text=True).stdout


def main() -> int:
    if not 2 <= len(sys.argv) <= 4:
        print("usage: error_budget.py <env> [days] [slo]", file=sys.stderr)
        return 2
    env = sys.argv[1]
    days = int(sys.argv[2]) if len(sys.argv) > 2 else 7
    slo = float(sys.argv[3]) if len(sys.argv) > 3 else 0.995

    try:
        arn = json.loads(aws("elbv2", "describe-load-balancers", "--names", f"orders-{env}-alb",
                             "--query", "LoadBalancers[0].LoadBalancerArn"))
    except subprocess.CalledProcessError as e:
        if "LoadBalancerNotFound" in e.stderr:
            print(f"error_budget: orders-{env}-alb doesn't exist ({env} is down): can't measure the budget")
        else:
            print(f"error_budget: AWS call failed (logged in?): {e.stderr.strip()}")
        return 2
    suffix = arn.split(":loadbalancer/", 1)[1]  # app/orders-dev-alb/0123456789abcdef: the metrics' dimension

    end = datetime.now(timezone.utc)
    start = end - timedelta(days=days)
    queries = [
        {"Id": i, "MetricStat": {"Metric": {"Namespace": "AWS/ApplicationELB", "MetricName": name,
                                            "Dimensions": [{"Name": "LoadBalancer", "Value": suffix}]},
                                 "Period": 86400, "Stat": "Sum"}}
        for i, name in (("req", "RequestCount"), ("t5", "HTTPCode_Target_5XX_Count"), ("e5", "HTTPCode_ELB_5XX_Count"))
    ]
    try:
        res = json.loads(aws("cloudwatch", "get-metric-data", "--metric-data-queries", json.dumps(queries),
                             "--start-time", start.isoformat(), "--end-time", end.isoformat()))
    except subprocess.CalledProcessError as e:
        print(f"error_budget: AWS call failed: {e.stderr.strip()}")
        return 2

    tot = {r["Id"]: sum(r["Values"]) for r in res["MetricDataResults"]}
    req, bad = tot.get("req", 0), tot.get("t5", 0) + tot.get("e5", 0)
    if req == 0:
        print(f"error_budget: no requests through orders-{env}-alb in {days} days: can't measure the budget")
        return 2
    allowed = req * (1 - slo)
    remaining = 1 - bad / allowed
    print(f"env={env} window={days}d requests={req:.0f} errors={bad:.0f} allowed={allowed:.1f} "
          f"budget_remaining={remaining:.1%}")
    return 0 if remaining > 0 else 1


if __name__ == "__main__":
    sys.exit(main())
