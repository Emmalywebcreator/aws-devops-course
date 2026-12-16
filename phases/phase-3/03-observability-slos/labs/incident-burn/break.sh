#!/usr/bin/env bash
# Module 3.3 incident lab — a "config hotfix" made outside Terraform, approved by the person who made it.
# Learners: run it, don't read it. Needs AWS CLI 2.34.49+ (blue/green approval, 2.6) and dev up with no
# deployment in progress. It sends NO traffic: start your traffic loop only when it says "Done".
set -euo pipefail
export AWS_REGION="${AWS_REGION:-us-east-1}"
CLUSTER=orders-dev SERVICE=orders-api

CUR="$(aws ecs describe-services --cluster "$CLUSTER" --services "$SERVICE" \
        --query 'services[0].taskDefinition' --output text)"
aws ecs describe-task-definition --task-definition "$CUR" --query taskDefinition --output json > /tmp/td.json

python3 - /tmp/td.json <<'PY'
import json, sys
p = sys.argv[1]
td = json.load(open(p))
for k in ["taskDefinitionArn", "revision", "status", "requiresAttributes", "compatibilities",
          "registeredAt", "registeredBy", "deregisteredAt"]:
    td.pop(k, None)
app = td["containerDefinitions"][0]
env = [e for e in app.get("environment", []) if e["name"] not in ("ERROR_RATE", "LOG_LEVEL")]
env += [{"name": "ERROR_RATE", "value": "0.3"}, {"name": "LOG_LEVEL", "value": "DEBUG"}]
app["environment"] = env
json.dump(td, open(p, "w"))
PY

NEW="$(aws ecs register-task-definition --cli-input-json file:///tmp/td.json \
        --query 'taskDefinition.taskDefinitionArn' --output text)"
rm -f /tmp/td.json
aws ecs update-service --cluster "$CLUSTER" --service "$SERVICE" --task-definition "$NEW" >/dev/null
echo "Working... (about 5-10 minutes; send no traffic yet)" >&2

# The person who made the hotfix approves it themselves (blue/green pause, 2.6).
for _ in $(seq 1 40); do
  DEPS="$(aws ecs list-service-deployments --cluster "$CLUSTER" --service "$SERVICE" --status IN_PROGRESS \
    --query 'serviceDeployments[].serviceDeploymentArn' --output text)"
  DEP="" HOOK=""
  if [ -n "$DEPS" ] && [ "$DEPS" != "None" ]; then
    # shellcheck disable=SC2086
    read -r DEP HOOK <<< "$(aws ecs describe-service-deployments --service-deployment-arns $DEPS \
      --query "serviceDeployments[?lifecycleHookDetails[?status=='AWAITING_ACTION']] | [0].[serviceDeploymentArn, lifecycleHookDetails[?status=='AWAITING_ACTION'] | [0].hookId]" \
      --output text)"
  fi
  if [ -n "$HOOK" ] && [ "$HOOK" != "None" ]; then
    aws ecs continue-service-deployment --service-deployment-arn "$DEP" --hook-id "$HOOK" --action CONTINUE >/dev/null
    break
  fi
  sleep 15
done
[ -n "$HOOK" ] && [ "$HOOK" != "None" ] || { echo "The change never reached the approval step: is dev up, with no other deployment running?" >&2; exit 1; }

# Wait out the bake (no traffic = no 5xx = the deploy alarm has nothing to roll back on).
aws ecs wait services-stable --cluster "$CLUSTER" --services "$SERVICE" \
  || aws ecs wait services-stable --cluster "$CLUSTER" --services "$SERVICE"
echo "Done. Start the traffic loop now."
