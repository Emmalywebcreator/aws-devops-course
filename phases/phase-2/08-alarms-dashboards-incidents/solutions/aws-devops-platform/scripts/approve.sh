#!/usr/bin/env bash
# Usage: scripts/approve.sh <env> continue|rollback
# Decide on a blue/green deployment that's paused for approval (2.6): continue = move users to the new
# version; rollback = keep the old one. Run it with YOUR credentials (CI can't approve its own releases).
# Needs AWS CLI 2.34.49 or newer (continue-service-deployment).
set -euo pipefail
ENV="${1:?usage: approve.sh <env> continue|rollback}"
case "${2:-}" in
  continue) ACTION=CONTINUE ;;
  rollback) ACTION=ROLLBACK ;;
  *) echo "usage: approve.sh <env> continue|rollback" >&2; exit 2 ;;
esac
CLUSTER="orders-$ENV"; SERVICE="orders-api"

DEPLOYMENTS="$(aws ecs list-service-deployments --cluster "$CLUSTER" --service "$SERVICE" --status IN_PROGRESS \
  --query 'serviceDeployments[].serviceDeploymentArn' --output text)"
[ -n "$DEPLOYMENTS" ] && [ "$DEPLOYMENTS" != "None" ] || { echo "approve: no deployment in progress on $CLUSTER/$SERVICE" >&2; exit 1; }

# The deployment that's waiting, and its hook: ContinueServiceDeployment needs both.
# shellcheck disable=SC2086  # several ARNs, space-separated, are several arguments
read -r DEPLOYMENT HOOK <<< "$(aws ecs describe-service-deployments --service-deployment-arns $DEPLOYMENTS \
  --query "serviceDeployments[?lifecycleHookDetails[?status=='AWAITING_ACTION']] | [0].[serviceDeploymentArn, lifecycleHookDetails[?status=='AWAITING_ACTION'] | [0].hookId]" \
  --output text)"
[ -n "${HOOK:-}" ] && [ "$HOOK" != "None" ] || { echo "approve: the deployment isn't waiting for approval (yet?): try again in a minute" >&2; exit 1; }

aws ecs continue-service-deployment --service-deployment-arn "$DEPLOYMENT" --hook-id "$HOOK" --action "$ACTION" > /dev/null
echo "approve: $ACTION sent for $CLUSTER/$SERVICE (hook $HOOK)"
