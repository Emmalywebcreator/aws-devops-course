#!/usr/bin/env bash
# Module 2.2 debugging lab: "Error acquiring the state lock".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# It simulates a teammate whose `terraform apply` was killed halfway (laptop lid closed, Wi-Fi gone): their lock
# is left behind next to the dev state. It writes ONE small object to your state bucket. No resources, no cost.
# Needs your AWS session (the module's "every new terminal" lines).
set -euo pipefail

export AWS_REGION="${AWS_REGION:-us-east-1}"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
BUCKET="tfstate-${ACCOUNT_ID}-${AWS_REGION}"
KEY="envs/dev/terraform.tfstate"

aws s3api head-object --bucket "$BUCKET" --key "$KEY" >/dev/null 2>&1 \
  || { echo "No s3://$BUCKET/$KEY: do Lab 2 first (the dev state must exist)." >&2; exit 1; }

LOCK_ID="$(python3 -c 'import uuid; print(uuid.uuid4())')"
TMP="$(mktemp)"; trap 'rm -f "$TMP"' EXIT
cat > "$TMP" <<EOF
{"ID":"$LOCK_ID","Operation":"OperationTypeApply","Info":"","Who":"sam@sams-laptop","Version":"1.17.2","Created":"$(date -u +%Y-%m-%dT%H:%M:%S.000000000Z)","Path":"$BUCKET/$KEY"}
EOF
aws s3api put-object --bucket "$BUCKET" --key "$KEY.tflock" --body "$TMP" >/dev/null
echo "Done. Sam's apply was interrupted (pretend it was an hour ago: the lock says when it was taken). Now try: terraform -chdir=infra/envs/dev plan -var \"image_tag=\$IMAGE_TAG\"" >&2
