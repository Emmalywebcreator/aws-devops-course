#!/usr/bin/env bash
# Module 2.7 debugging lab: "the SLO report says nobody is using the API".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# Run it from your repo root (~/aws-devops-platform) with dev up. It releases the image dev runs now with
# one setting changed, the way someone trying to cut CloudWatch costs might have, and approves it.
# No new resources.
set -euo pipefail
[ -d infra/envs/dev ] && [ -x scripts/approve.sh ] || { echo "Run this from your repo root, after Lab 2." >&2; exit 1; }
DIR=infra/envs/dev
LIVE="$(terraform -chdir="$DIR" output -raw image_tag)"

terraform -chdir="$DIR" apply -auto-approve -input=false -var "image_tag=$LIVE" -var 'failure_flags={LOG_LEVEL="ERROR"}' > /dev/null

for _ in $(seq 30); do
  if ./scripts/approve.sh dev continue 2>/dev/null; then
    echo "Done: a release is going live. In 10 minutes, run your SLO report as usual (with traffic running)." >&2
    exit 0
  fi
  sleep 10
done
echo "The release never paused for approval within 5 minutes: run ./scripts/approve.sh dev continue yourself." >&2
exit 1
