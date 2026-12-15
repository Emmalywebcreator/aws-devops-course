#!/usr/bin/env bash
# Usage: scripts/sli.sh <env> [minutes]     (default: the last 15 minutes)
# Measure the two SLIs for /orders from the app's JSON logs (2.7), with CloudWatch Logs Insights,
# and compare them with the SLOs in docs/slo.md:
#   availability = share of /orders requests that did NOT answer 5xx      SLO: 99.5%
#   latency      = share of /orders requests answered within 300 ms       SLO: 95%
set -euo pipefail
ENV="${1:?usage: sli.sh <env> [minutes]}"; MINUTES="${2:-15}"
LOG_GROUP="/ecs/orders-$ENV"
END="$(date +%s)"; START=$(( END - MINUTES * 60 ))
BASE='filter msg = "request" and path = "/orders"'

# Run one Logs Insights query and print the single number it returns (field "n").
q() {
  local id status out
  id="$(aws logs start-query --log-group-name "$LOG_GROUP" --start-time "$START" --end-time "$END" \
          --query-string "$1" --query queryId --output text)"
  for _ in $(seq 60); do
    out="$(aws logs get-query-results --query-id "$id" --output json)"
    status="$(printf '%s' "$out" | python3 -c 'import json,sys; print(json.load(sys.stdin)["status"])')"
    case "$status" in
      Complete) printf '%s' "$out" | python3 -c '
import json, sys
rows = json.load(sys.stdin)["results"]
print(next((f["value"] for f in rows[0] if f["field"] == "n"), 0) if rows else 0)'; return 0 ;;
      Failed|Cancelled|Timeout) echo "sli: query $status" >&2; return 1 ;;
    esac
    sleep 1
  done
  echo "sli: query took too long" >&2; return 1
}

total="$(q "$BASE | stats count(*) as n")"
errors="$(q "$BASE | filter status >= 500 | stats count(*) as n")"
fast="$(q "$BASE | filter latency_ms <= 300 | stats count(*) as n")"
p95="$(q "$BASE | stats pct(latency_ms, 95) as n")"

python3 - "$MINUTES" "$total" "$errors" "$fast" "$p95" <<'PY'
import sys
minutes, total, errors, fast = (int(float(x)) for x in sys.argv[1:5])
p95 = float(sys.argv[5] or 0)
print(f"sli: last {minutes} min, /orders: {total} requests, {errors} answered 5xx, p95 latency {p95:.0f} ms")
if total == 0:
    print("sli: no requests logged: nothing to measure (is there traffic? are the logs arriving?)")
    sys.exit(0)
for name, good, slo in (("availability", total - errors, 99.5), ("latency <= 300 ms", fast, 95.0)):
    pct = 100 * good / total
    print(f"sli: {name:<18} {pct:6.2f}%   SLO {slo}%   {'met' if pct >= slo else 'MISSED'}")
PY
