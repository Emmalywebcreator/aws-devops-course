#!/usr/bin/env bash
# Module 1.5 debugging lab: "Not authorized to perform sts:AssumeRoleWithWebIdentity".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# It simulates a teammate who "fixed" the gha-deploy role's trust policy by hand, copying the subject
# format from an older blog post. It changes ONE thing in AWS: the role's trust policy. No cost.
# Needs the same AWS credentials as the labs (the module's "every new terminal" lines).
set -euo pipefail

ROLE="gha-deploy"
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

aws iam get-role --role-name "$ROLE" >/dev/null 2>&1 || { echo "No role $ROLE: do Lab 2 first (terraform apply)." >&2; exit 1; }

# Current trust policy, with the numeric IDs removed from the subject ("repo:owner@123/repo@456:..." -> "repo:owner/repo:...")
aws iam get-role --role-name "$ROLE" --query 'Role.AssumeRolePolicyDocument' --output json \
  | sed -E 's/@[0-9]+//g' > "$TMP"
grep -q 'repo:' "$TMP" || { echo "Unexpected trust policy; nothing changed." >&2; exit 1; }

aws iam update-assume-role-policy --role-name "$ROLE" --policy-document "file://$TMP"
echo "Done. A teammate just 'tidied up' the trust policy of $ROLE." >&2
echo "Now re-run the last 'CI' run on main (Actions tab -> the run -> Re-run all jobs) and watch the publish job." >&2
