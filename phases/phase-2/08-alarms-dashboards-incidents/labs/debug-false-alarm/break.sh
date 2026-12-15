#!/usr/bin/env bash
# Module 2.8 debugging lab: "the alarm that cries wolf".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# Run it from your repo root (~/aws-devops-platform) with dev up and the "every new terminal" lines done.
# It makes a small "clean-up" edit to your monitoring module and applies it (no release, no new resources).
set -euo pipefail
F=infra/modules/monitoring/main.tf
[ -f "$F" ] || { echo "Run this from your repo root, after Lab 3." >&2; exit 1; }
export AWS_REGION="${AWS_REGION:-us-east-1}"
LINE='  target_groups = [var.target_group_arn_suffix, var.alternate_target_group_arn_suffix]'
grep -qxF "$LINE" "$F" || { echo "$F doesn't have the line from Lab 2 (already broken, or changed?)." >&2; exit 1; }

# Which target group are users on right now? (the HTTP :80 rule's weights, 2.6)
LB="$(aws elbv2 describe-load-balancers --names orders-dev-alb --query 'LoadBalancers[0].LoadBalancerArn' --output text)"
LISTENER="$(aws elbv2 describe-listeners --load-balancer-arn "$LB" --query 'Listeners[?Port==`80`].ListenerArn' --output text)"
LIVE_TG="$(aws elbv2 describe-rules --listener-arn "$LISTENER" \
  --query 'Rules[?!IsDefault].Actions[].ForwardConfig.TargetGroups[?Weight > `0`][].TargetGroupArn' --output text)"
case "$LIVE_TG" in
  *targetgroup/orders-dev-tg-alt/*) KEEP=var.target_group_arn_suffix ;;          # users on tg-alt: watch only tg
  *targetgroup/orders-dev-tg/*)     KEEP=var.alternate_target_group_arn_suffix ;; # users on tg: watch only tg-alt
  *) echo "Couldn't tell which target group is live ($LIVE_TG): is dev up, with no deployment in progress?" >&2; exit 1 ;;
esac

# "One of the two lines on the dashboard is always flat. Watch the one that matters."
python3 - "$F" "$LINE" "  target_groups = [$KEEP, $KEEP] # simplified" <<'PY'
import sys
path, old, new = sys.argv[1:]
text = open(path).read()
open(path, "w").write(text.replace(old + "\n", new + "\n", 1))
PY
LIVE="$(terraform -chdir=infra/envs/dev output -raw image_tag)"
terraform -chdir=infra/envs/dev apply -auto-approve -input=false -var "image_tag=$LIVE" > /dev/null
echo "Done. Leave traffic.sh running and check your email in about 5 minutes." >&2
