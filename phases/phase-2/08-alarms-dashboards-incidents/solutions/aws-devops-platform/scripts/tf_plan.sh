#!/usr/bin/env bash
# Usage: scripts/tf_plan.sh <env>
# Plan an environment against what is deployed now: its shared state, and the image tag it runs.
# Exit codes are terraform plan -detailed-exitcode's: 0 = no changes, 2 = changes, 1 = error.
set -uo pipefail
ENV="${1:?usage: tf_plan.sh <env>}"
DIR="infra/envs/$ENV"
# Monitoring (2.8) needs to know where alarm emails go. Locally: export TF_VAR_alert_email=you@example.com
[ -n "${TF_VAR_alert_email:-}" ] || { echo "tf_plan: set TF_VAR_alert_email (CI: the ALERT_EMAIL secret)" >&2; exit 1; }

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)" || exit 1
terraform -chdir="$DIR" init -input=false -no-color \
  -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1" >/dev/null || exit 1

# Use the image that's deployed now, so the plan shows what the CODE changes, not a new release.
# Nothing deployed (dev torn down): any tag will do, the plan shows a full build anyway.
TAG="$(terraform -chdir="$DIR" output -raw image_tag 2>/dev/null)" || TAG=""
[ -n "$TAG" ] || TAG="sha-000000000000"
echo "planning $ENV with image_tag=$TAG"

# -lock-timeout: if a deploy holds the state lock, wait for it (up to 10 minutes) instead of failing.
terraform -chdir="$DIR" plan -input=false -no-color -lock-timeout=10m -detailed-exitcode -var "image_tag=$TAG"
