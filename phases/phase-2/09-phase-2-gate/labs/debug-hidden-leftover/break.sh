#!/usr/bin/env bash
# Module 2.9 debugging lab: "teardown says clean, the bill says otherwise".
# Learners: run this, don't read it first. The walkthrough is in ../../solutions/debugging-lab.md.
#
# Run it with the "every new terminal" lines done (any folder; dev can be up or down).
# It leaves ONE small thing billing in your account, the way a teammate's forgotten experiment would:
# about USD 0.005 an hour (USD 0.12 a day) until you find it and remove it. Module 2.9 section 9 removes it too.
set -euo pipefail

REGION=us-west-2          # deliberately NOT us-east-1
MARK=lab                  # a tag only this lab uses, so section 9 can find exactly this and nothing of yours
VALUE=debug-2-9

aws sts get-caller-identity --query Account --output text >/dev/null \
  || { echo "break: not logged in to AWS (run the 'every new terminal' lines)" >&2; exit 2; }

already="$(aws ec2 describe-addresses --region "$REGION" --filters "Name=tag:$MARK,Values=$VALUE" \
  --query 'Addresses[].AllocationId' --output text)"
[ -z "$already" ] || { echo "break: already set up. Nothing changed." >&2; exit 1; }

aws ec2 allocate-address --region "$REGION" --domain vpc \
  --tag-specifications "ResourceType=elastic-ip,Tags=[{Key=$MARK,Value=$VALUE}]" \
  --query 'AllocationId' --output text >/dev/null

cat >&2 <<'EOF'
break: done.

  Last week a teammate "tried something quickly" during the incident drill, then said they'd cleaned up.
  Every check you have says the account is clean. Tomorrow's Cost Explorer won't agree.
  Start with: python3 scripts/check_tags.py dev   (don't run teardown.sh: Lab 4's T1 does that)
EOF
