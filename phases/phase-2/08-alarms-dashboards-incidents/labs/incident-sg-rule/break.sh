#!/usr/bin/env bash
# Module 2.8 incident drill. Learners: run this, don't read it first. The walkthrough is in
# ../../solutions/incident-drill.md.
#
# Run it from your repo root (~/aws-devops-platform) with dev up and the "every new terminal" lines done.
# It makes one hand-made change in your AWS account, the kind of change someone might make in the console
# while "tidying up". It creates nothing and costs nothing; Terraform puts it back in Lab 4.
set -euo pipefail
[ -d infra/envs/dev ] || { echo "Run this from your repo root, after Lab 3." >&2; exit 1; }
export AWS_REGION="${AWS_REGION:-us-east-1}"

SG="$(aws ec2 describe-security-groups --filters Name=group-name,Values=orders-dev-app-sg \
  --query 'SecurityGroups[0].GroupId' --output text)"
[ "$SG" != "None" ] || { echo "No orders-dev-app-sg: is dev up?" >&2; exit 1; }

RULES="$(aws ec2 describe-security-group-rules --filters Name=group-id,Values="$SG" \
  --query 'SecurityGroupRules[?IsEgress==`false`].SecurityGroupRuleId' --output text)"
[ -n "$RULES" ] && [ "$RULES" != "None" ] || { echo "Nothing to change: has this already been run?" >&2; exit 1; }

# shellcheck disable=SC2086  # one or more rule IDs, separated by spaces
aws ec2 revoke-security-group-ingress --group-id "$SG" --security-group-rule-ids $RULES > /dev/null
date -u +"Done at %H:%M UTC. Write that time down: it's when the incident started. Now wait for an email." >&2
