# Phase 1 exit gate (module 1.6)

Phase 2 unlocks only when **all four** parts pass: **A** path complete, **B** debugging labs, **C** pipeline proven and account clean, **D** written explanations. Module [1.6](../phases/phase-1/06-phase-1-gate/module.md) walks you through collecting the evidence. Put everything in **`docs/phase-1-evidence.md`** in your `aws-devops-platform` repo (the template is in 1.6's `labs/templates/`).

Before pasting any command output, replace your 12-digit AWS account ID with `<account-id>`:

```bash
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
<command> | sed "s/$ACCOUNT_ID/<account-id>/g"
```

## Gate A: Path complete

You completed modules 1.1–1.5, and passed each one's Self-check (answers in its `solutions/self-check.md`). Write the date you finished each.

## Gate B: Debugging labs 1.1–1.5

For each of modules 1.1, 1.2, 1.3, 1.4 and 1.5, paste the debugging lab's **"Done when"** commands and their output (for 1.3 and 1.5, which are checked on GitHub, a screenshot of the green check instead), plus one sentence per cause explaining why it broke.

## Gate C: Pipeline proven, account clean

Run every check below on the **same day**, after module 1.6's Labs 1–2, from `~/aws-devops-platform`, with the usual session lines (1.4):

```bash
cd ~/aws-devops-platform
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
aws login --profile p0-admin          # if needed
eval "$(aws configure export-credentials --profile p0-admin --format env)"
git switch main && git pull
```

```bash
# P1 — the image built from main's latest commit is in ECR, and reports that commit at /version
TAG="sha-$(git rev-parse HEAD | cut -c1-12)"; echo "$TAG"
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag="$TAG" --query 'imageDetails[0].imageTags[0]' --output text
# expect: the same sha-… twice
REGISTRY="$(aws sts get-caller-identity --query Account --output text).dkr.ecr.us-east-1.amazonaws.com"
aws ecr get-login-password | docker login --username AWS --password-stdin "$REGISTRY"
docker run -d --rm --name gate-check -p 8000:8000 "$REGISTRY/aws-devops-platform:$TAG"
curl -s --retry 15 --retry-all-errors --retry-delay 1 http://127.0.0.1:8000/version; echo
docker stop gate-check
# expect: Login Succeeded, then {"version":"<the same sha-…>"}

# P2 — infrastructure matches the code (no drift)
terraform -chdir=infra/bootstrap plan -detailed-exitcode >/dev/null; echo "plan exit: $?"
# expect: plan exit: 0

# P3 — no state, no secrets, no keys in Git or on your user
git ls-files | grep -cE '\.tfstate|(^|/)\.env$'          # expect: 0
ME="$(aws sts get-caller-identity --query Arn --output text | cut -d/ -f2)"; echo "$ME"   # your admin user's name
aws iam list-access-keys --user-name "$ME" --query 'AccessKeyMetadata[].AccessKeyId' --output json   # expect: []
#   (--user-name is required here: your aws login session uses temporary credentials)

# P4 — the CI role can still only push to this one repository
ROLE_ARN="$(terraform -chdir=infra/bootstrap output -raw deploy_role_arn)"
REPO_ARN="$(aws ecr describe-repositories --repository-names aws-devops-platform --query 'repositories[0].repositoryArn' --output text)"
aws iam simulate-principal-policy --policy-source-arn "$ROLE_ARN" --action-names ecr:PutImage ecr:DeleteRepository \
  --resource-arns "$REPO_ARN" --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
# expect: ecr:PutImage allowed, ecr:DeleteRepository implicitDeny

# P5 — the registry stays small
aws ecr describe-images --repository-name aws-devops-platform --query 'length(imageDetails)'
# expect: about 10 at most

# P6 — only the long-lived Phase 1 resources exist, and nothing from Phase 0 is left running
aws resourcegroupstaggingapi get-resources --tag-filters Key=course,Values=aws-devops-platform Key=phase,Values=1 \
  --query 'ResourceTagMappingList[].ResourceARN' --output text | tr '\t' '\n' | sed 's/.*:\([a-z-]*\)\/.*/\1/' | sort
# expect: repository, and possibly oidc-provider and role; nothing else. (This list comes from the Resource Groups
#         Tagging API, the AWS service that finds resources by their tags; it doesn't cover every IAM type,
#         so the role is also checked directly below.)
aws iam get-role --role-name gha-deploy --query 'Role.RoleName' --output text      # expect: gha-deploy
aws resourcegroupstaggingapi get-resources --tag-filters Key=course,Values=aws-devops-platform Key=phase,Values=0 \
  --query 'ResourceTagMappingList[].ResourceARN' --output json
# expect: []
for r in $(aws ec2 describe-regions --query 'Regions[].RegionName' --output text); do
  aws ec2 describe-instances --region "$r" --filters Name=instance-state-name,Values=pending,running,stopping,stopped \
    --query 'Reservations[].Instances[].InstanceId' --output text | sed "s/^/$r instance /"
  aws ec2 describe-addresses --region "$r" --query 'Addresses[].PublicIp' --output text | sed "s/^/$r elastic-ip /"
  aws ec2 describe-nat-gateways --region "$r" --filter Name=state,Values=pending,available \
    --query 'NatGateways[].NatGatewayId' --output text | sed "s/^/$r nat /"
  aws ec2 describe-volumes --region "$r" --filters Name=status,Values=available \
    --query 'Volumes[].VolumeId' --output text | sed "s/^/$r unattached-volume /"
done
# expect: no output
aws s3api list-buckets --query "Buckets[?starts_with(Name,'p0-')].Name" --output json
# expect: []   (Phase 0's buckets, tagged or not, in any region)
```

**P7 — the pipeline itself (a screenshot):** your repo's **Actions** tab, showing the **CI** run for the merge commit of 1.6 Lab 1 on `main` with all three jobs (`test`, `image`, `publish`) green. Save it as `docs/phase-1-pipeline.png` (UI as of 2026-12-13, not click-checked).

**If P6 still lists something you've just deleted:** wait 15 minutes and re-run; the tagging list lags. If a resource really exists, find out which module made it and run that module's teardown.

**Gate C pass threshold:** P1–P6 all match their `expect` lines, and the P7 screenshot exists.

## Gate D: Written explanations

In `docs/phase-1-evidence.md`, **in your own words** (notes allowed; copied or AI-written text is not):

| # | Prompt | Maps to |
|---|---|---|
| E1 | **OIDC instead of keys.** How does your `publish` job get permission to push to ECR without any stored AWS key? Explain the token, the trust policy's `aud` and `sub` conditions (including why your `sub` contains numeric IDs), and why a pull request can't use the role. (150–250 words) | 1.5 |
| E2 | **Terraform state.** What is `terraform.tfstate` for, why isn't it in Git, what is drift, and what would you do if the state file were lost but the resources still existed? Use your `infra/bootstrap` as the example. (150–250 words) | 1.4 |
| E3 | **Your pipeline, end to end.** Walk through what happens from opening a pull request to an image in ECR: which jobs run when, what `needs` and the `publish` job's `if:` do, and how pinned versions and lock files make the CI build reproducible. Say how someone can tell which code is inside an image. (150–250 words) | 1.1–1.3, 1.5 |

Plus an updated **`README.md`** (the Phase 1 write-up): what the service is, how to run and test it locally, what CI does, how images are published and tagged, how to check which version is running, what it costs to keep, how to tear it down, and what's not built yet (for example: nothing runs in AWS yet; only images are stored).

**Scoring:** E1–E3 each score **0, 1 or 2** against the rubric in `/solutions/assessments/phase-1-exit-gate-key.md` (not linked from the course pages). Self-grading is allowed if you quote the sentence that earns each point; a mentor grades instead if you have one. The README passes if it covers every item in the list above.

**Gate D pass threshold:** every explanation scores at least **1**, the total is at least **5 out of 6**, and the README passes.

**Routing on failure:** for each explanation below threshold, re-read the Concepts of the module(s) in its "Maps to" column and rewrite only that explanation, after at least 24 hours: a day's gap shows the idea stuck, not just the wording. Parts that already passed still count.

## Gate result

| A | B | C | D | Result |
|---|---|---|---|---|
| ✅ | ✅ | ✅ | ✅ | **Phase 1 passed. Phase 2 unlocked.** Record the date in your evidence file. |
| any ❌ | | | | Fix only the failing part, then re-check that part. |

**Deliverables:** `docs/phase-1-evidence.md`, `docs/phase-1-pipeline.png` and the updated `README.md`, merged to `main` of `aws-devops-platform`.

---

## Last verified

- **Drafted:** 2026-12-13.
- **Run by a human end to end:** ❌ not yet.
- **Commands:** flags checked against the AWS CLI 2.33.14 help and the commands used in modules 1.4 and 1.5; no real-account run. The P6 `sed` that shortens ARNs to their resource type was checked against example ARNs only.
