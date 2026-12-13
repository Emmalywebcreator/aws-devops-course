#!/usr/bin/env bash
# Module 2.6 debugging lab: "a bad release went live, and nothing rolled it back".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# Run it from your repo root (~/aws-devops-platform) with dev up. It:
#  1. releases the image dev runs now with ERROR_RATE=0.5 (a release with a bug), through Terraform,
#  2. edits the deploy alarm the way a teammate "tidying up" in the console might have,
#  3. approves the release for you, like a hurried approver.
# No new resources. It ends with dev serving the bad release (until you fix it).
set -euo pipefail
[ -d infra/envs/dev ] && [ -x scripts/approve.sh ] || { echo "Run this from your repo root, after Lab 2." >&2; exit 1; }
DIR=infra/envs/dev
LIVE="$(terraform -chdir="$DIR" output -raw image_tag)"

terraform -chdir="$DIR" apply -auto-approve -input=false -var "image_tag=$LIVE" -var 'failure_flags={ERROR_RATE="0.5"}' > /dev/null

# The teammate's edit: same alarm, same threshold, but pointed at another load balancer's metrics.
aws cloudwatch put-metric-alarm \
  --alarm-name orders-dev-deploy-5xx \
  --alarm-description "Rolls back an orders-api deployment when the app answers 5xx (used by the ECS service, not for paging)" \
  --namespace AWS/ApplicationELB --metric-name HTTPCode_Target_5XX_Count \
  --dimensions Name=LoadBalancer,Value=app/orders-dev-alb-old/0123456789abcdef \
  --statistic Sum --period 60 --evaluation-periods 1 --threshold 5 \
  --comparison-operator GreaterThanOrEqualToThreshold --treat-missing-data notBreaching

for _ in $(seq 30); do
  if ./scripts/approve.sh dev continue 2>/dev/null; then
    echo "Done: today's release is approved and going live. Send traffic to http://$(terraform -chdir="$DIR" output -raw alb_dns_name)/orders and watch." >&2
    exit 0
  fi
  sleep 10
done
echo "The release never paused for approval within 5 minutes: check the Deploy/ECS events, then run ./scripts/approve.sh dev continue yourself." >&2
exit 1
