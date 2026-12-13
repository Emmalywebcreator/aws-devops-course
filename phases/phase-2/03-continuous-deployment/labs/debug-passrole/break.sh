#!/usr/bin/env bash
# Module 2.3 debugging lab: "the deploy job can't register the task definition".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# It simulates a teammate who "trimmed" the gha-deploy role's deploy-dev policy by hand ("CI doesn't need IAM
# permissions, surely"). It changes ONE inline policy in AWS. No resources, no cost. Needs your AWS session.
set -euo pipefail

ROLE="gha-deploy"; POLICY="deploy-dev"
TMP="$(mktemp)"; trap 'rm -f "$TMP"' EXIT

aws iam get-role-policy --role-name "$ROLE" --policy-name "$POLICY" --query PolicyDocument --output json > "$TMP" \
  || { echo "No $POLICY policy on $ROLE: do Lab 2 first." >&2; exit 1; }
python3 - "$TMP" <<'PY'
import json, sys
p = sys.argv[1]
doc = json.load(open(p))
before = len(doc["Statement"])
doc["Statement"] = [s for s in doc["Statement"] if "iam:PassRole" not in json.dumps(s.get("Action", []))]
if len(doc["Statement"]) == before:
    sys.exit("Nothing to trim: the policy has no iam:PassRole statement.")
json.dump(doc, open(p, "w"))
PY
aws iam put-role-policy --role-name "$ROLE" --policy-name "$POLICY" --policy-document "file://$TMP"
echo "Done: a teammate just trimmed $ROLE's $POLICY policy. Now merge any small change to main (or re-run the last Deploy run) with dev up." >&2
