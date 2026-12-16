#!/usr/bin/env python3
"""sum_groups.py: add up a Cost Explorer get-cost-and-usage answer, group by group (module 2.9).

    aws ce get-cost-and-usage ... --group-by Type=TAG,Key=phase --output json | python3 sum_groups.py
    aws ce get-cost-and-usage ... --granularity DAILY ... --output json | python3 sum_groups.py --each

Without --each: one line per group, summed over every period in the answer (a month, or several), then a total.
With --each: one block per period (a day or a month), so you can see which day cost what.

Group names are printed as Cost Explorer returns them. For a tag, that's "<key>$<value>": "phase$2" is everything
tagged phase=2, and "phase$" (nothing after the $) is everything WITHOUT that tag.

Reads only standard input; needs no AWS access and no Python packages.
"""
import json
import sys
from collections import defaultdict


def amount(group: dict) -> float:
    """The UnblendedCost of one group, in USD."""
    return float(group["Metrics"]["UnblendedCost"]["Amount"])


def label(keys: list) -> str:
    """Cost Explorer's group name, with a note when it's the 'no such tag' group."""
    name = " / ".join(keys)
    return f"{name} (untagged)" if name.endswith("$") else name


def main() -> int:
    each = "--each" in sys.argv[1:]
    try:
        answer = json.load(sys.stdin)
        periods = answer["ResultsByTime"]
    except (json.JSONDecodeError, KeyError, TypeError):
        print("sum_groups: expected the JSON from 'aws ce get-cost-and-usage ... --output json'", file=sys.stderr)
        return 2

    totals: dict = defaultdict(float)
    estimated = False
    for period in periods:
        estimated = estimated or period.get("Estimated", False)
        groups = period.get("Groups", [])
        if each:
            day_total = sum(amount(g) for g in groups)
            print(f"{period['TimePeriod']['Start']}  total USD {day_total:8.2f}")
        for g in groups:
            totals[label(g["Keys"])] += amount(g)
            if each and amount(g) >= 0.005:  # skip groups that round to USD 0.00
                print(f"    {label(g['Keys']):<45} USD {amount(g):8.2f}")

    if not totals:
        print("sum_groups: no cost groups in this answer: no costs in this period, or Cost Explorer isn't grouping by this tag yet (up to 24 h after activation)")
        return 1
    if not each:
        for name, usd in sorted(totals.items(), key=lambda kv: -kv[1]):
            print(f"{name:<45} USD {usd:8.2f}")
    print(f"{'TOTAL':<45} USD {sum(totals.values()):8.2f}")
    if estimated:
        print("(some of these figures are estimates: the current month isn't final until the bill is)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
