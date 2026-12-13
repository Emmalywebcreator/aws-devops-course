#!/usr/bin/env bash
# Module 2.4 debugging lab: "the plan job can't get AWS credentials".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# It simulates a teammate who "tidied up" gha-plan's trust policy by hand so that it matches gha-deploy's
# (main only). It changes ONE trust policy in AWS. No resources, no cost. Needs your AWS session.
set -euo pipefail

ROLE="gha-plan"
TMP="$(mktemp)"; trap 'rm -f "$TMP"' EXIT

aws iam get-role --role-name "$ROLE" --query Role.AssumeRolePolicyDocument --output json > "$TMP" \
  || { echo "No $ROLE role: do Lab 1 first." >&2; exit 1; }
python3 - "$TMP" <<'PY'
import json, sys
p = sys.argv[1]
doc = json.load(open(p))
changed = False
for st in doc["Statement"]:
    for test, kv in st.get("Condition", {}).items():
        key = "token.actions.githubusercontent.com:sub"
        if key in kv:
            vals = kv[key] if isinstance(kv[key], list) else [kv[key]]
            keep = [v for v in vals if not v.endswith(":pull_request")]
            if keep != vals:
                kv[key] = keep[0] if len(keep) == 1 else keep
                changed = True
if not changed:
    sys.exit("Nothing to tidy: the trust policy has no pull_request subject.")
json.dump(doc, open(p, "w"))
PY
aws iam update-assume-role-policy --role-name "$ROLE" --policy-document "file://$TMP"
echo "Done: a teammate just tidied $ROLE's trust policy. Now push a small change under infra/ to an open pull request." >&2
