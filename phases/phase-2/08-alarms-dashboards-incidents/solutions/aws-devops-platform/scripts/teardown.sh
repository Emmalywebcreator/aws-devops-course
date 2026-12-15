#!/usr/bin/env bash
# teardown.sh <env>: destroy infra/envs/<env>, then prove nothing tagged env=<env> is left.
#   ./scripts/teardown.sh dev
# Exit 0 only when the destroy succeeded AND check_tags.py finds nothing. Run from the repo root.
set -euo pipefail

ENV="${1:?usage: scripts/teardown.sh <env>}"
DIR="infra/envs/$ENV"
[ -d "$DIR" ] || { echo "teardown: no $DIR (run from the repo root)" >&2; exit 2; }
export AWS_REGION="${AWS_REGION:-us-east-1}"

# destroy needs a value for every required variable; the tag doesn't matter for deleting
IMAGE_TAG="$(terraform -chdir="$DIR" output -raw image_tag 2>/dev/null || echo none)"
export TF_VAR_alert_email="${TF_VAR_alert_email:-unused@example.com}"   # same: any address will do (2.8)

# Blue/green (2.6): a deployment paused for approval would keep its green task while the service is deleted.
# Roll it back first, so the service has one deployment and one task when the destroy starts.
if [ -x scripts/approve.sh ]; then
  scripts/approve.sh "$ENV" rollback 2>/dev/null && sleep 30 || true
fi

echo "teardown: destroying $DIR" >&2
terraform -chdir="$DIR" destroy -auto-approve -lock-timeout=10m -var "image_tag=$IMAGE_TAG"  # wait if a CI plan holds the lock

# destroy only DEREGISTERS task definitions (they stay INACTIVE, tagged, forever); delete them for real
# (--family-prefix also matches longer names like orders-dev2, so keep only this exact family)
for td in $(aws ecs list-task-definitions --family-prefix "orders-$ENV" --status INACTIVE \
    --query 'taskDefinitionArns' --output text 2>/dev/null | tr '\t' '\n' | grep -E ":task-definition/orders-$ENV:[0-9]+$"); do
  echo "teardown: deleting inactive $td" >&2
  aws ecs delete-task-definitions --task-definitions "$td" >/dev/null || echo "teardown: could not delete $td (harmless: no cost)" >&2
done

# Dashboards can't carry tags (2.8), so check_tags.py can't see them: check by name.
left="$(aws cloudwatch list-dashboards --dashboard-name-prefix "orders-$ENV" \
  --query "DashboardEntries[?DashboardName=='orders-$ENV'].DashboardName" --output text)" || exit 2
if [ -n "$left" ]; then echo "teardown: dashboard $left still exists" >&2; exit 1; fi

echo "teardown: checking for anything still tagged env=$ENV" >&2
for i in 1 2 3 4 5 6; do
  if python3 "$(dirname "$0")/check_tags.py" "$ENV"; then exit 0; fi
  [ "$i" -lt 6 ] && { echo "teardown: the tag list can lag behind deletes; checking again in 30 s ($i/6)" >&2; sleep 30; }
done
echo "teardown: resources are still listed after 3 minutes. Check each ARN above; run this script again." >&2
exit 1
