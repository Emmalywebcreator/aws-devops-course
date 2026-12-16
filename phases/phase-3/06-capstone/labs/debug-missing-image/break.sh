#!/usr/bin/env bash
# Module 3.6 debugging lab: a teammate's promotion PR. Learners: run it, don't read it first.
# Run from your repo root, with staging up and running a real release. It changes ONE file, on a new
# local branch, and commits it. It touches nothing in AWS: you'll apply it yourself, as a reviewer would.
set -euo pipefail
F=infra/envs/staging/release.auto.tfvars
[ -f "$F" ] || { echo "No $F: run this from your aws-devops-platform repo root, after 3.1." >&2; exit 1; }
git diff --quiet && git diff --cached --quiet || { echo "Commit or stash your changes first." >&2; exit 1; }
git rev-parse --verify -q promote/hotfix-candidate >/dev/null && { echo "Already set up: branch promote/hotfix-candidate exists." >&2; exit 1; }

# A build tag in the right format, for an image that isn't in ECR (an expired build, or a typo).
TAG="sha-$(head -c 6 /dev/urandom | od -An -tx1 | tr -d ' \n')"
git switch -q -c promote/hotfix-candidate
echo "image_tag = \"$TAG\"" > "$F"
git add "$F"
git commit -q -m "Promote $TAG to staging (hotfix candidate)"
cat >&2 <<MSG
Done: branch promote/hotfix-candidate, one commit: "Promote $TAG to staging (hotfix candidate)".
A teammate opened this as a pull request and asked you to apply it to staging. Its CI plan was green.
MSG
