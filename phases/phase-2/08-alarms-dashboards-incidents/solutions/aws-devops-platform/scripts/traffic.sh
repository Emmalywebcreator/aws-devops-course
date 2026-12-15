#!/usr/bin/env bash
# Usage: scripts/traffic.sh <base-url> <seconds>      e.g. scripts/traffic.sh "http://$ALB" 300
# Pretend to be users (2.7): about one request a second to /orders (4 reads, then 1 new order), each with
# its own X-Request-Id. Prints a count of answers by status code at the end.
set -uo pipefail
URL="${1:?usage: traffic.sh <base-url> <seconds>}"; SECONDS_TO_RUN="${2:?usage: traffic.sh <base-url> <seconds>}"
declare -A codes=()
end=$(( $(date +%s) + SECONDS_TO_RUN )); i=0
while [ "$(date +%s)" -lt "$end" ]; do
  i=$((i + 1)); rid="traffic-$(date +%s)-$i"
  if [ $((i % 5)) -eq 0 ]; then
    code="$(curl -s -m 5 -o /dev/null -w '%{http_code}' -H "X-Request-Id: $rid" -H 'content-type: application/json' \
              -X POST -d '{"item":"tea","quantity":1}' "$URL/orders")"
  else
    code="$(curl -s -m 5 -o /dev/null -w '%{http_code}' -H "X-Request-Id: $rid" "$URL/orders")"
  fi
  codes[$code]=$(( ${codes[$code]:-0} + 1 ))
  sleep 1
done
for c in "${!codes[@]}"; do echo "traffic: $c x ${codes[$c]}"; done | sort
