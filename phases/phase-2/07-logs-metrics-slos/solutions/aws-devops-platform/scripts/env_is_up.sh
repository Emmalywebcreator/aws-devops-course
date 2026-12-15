#!/usr/bin/env bash
# Usage: scripts/env_is_up.sh <env>     (prints up=true or up=false, for $GITHUB_OUTPUT)
# "Up" = the service orders-<env>/orders-api exists, is ACTIVE and wants at least one task.
# A missing cluster or service means down. Any OTHER error (throttling, a missing permission) exits 1,
# so a workflow fails instead of quietly treating the environment as down.
set -uo pipefail
ENV="${1:?usage: env_is_up.sh <env>}"
ERR="$(mktemp)"; trap 'rm -f "$ERR"' EXIT

if ! want="$(aws ecs describe-services --cluster "orders-$ENV" --services orders-api \
               --query 'services[?status==`ACTIVE`].desiredCount' --output text 2>"$ERR")"; then
  grep -q ClusterNotFoundException "$ERR" || { cat "$ERR" >&2; exit 1; }
  want=""
fi
if [ -n "$want" ] && [ "$want" != "None" ] && [ "$want" -ge 1 ]; then
  echo "up=true"
else
  echo "up=false"
fi
