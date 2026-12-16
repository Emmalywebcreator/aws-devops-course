# Phase 2 exit gate (module 2.9)

Phase 3 unlocks only when **all four** parts pass:

- **A:** path complete.
- **B:** debugging labs.
- **C:** rebuilt, torn down and costed.
- **D:** written explanations, decision records and the summary.

Module [2.9](../phases/phase-2/09-phase-2-gate/module.md) walks you through collecting the evidence. Put everything in **`docs/phase-2-evidence.md`** in your `aws-devops-platform` repo. The template is in 2.9's `labs/templates/`.

Before pasting any command output, replace your 12-digit AWS account ID with `<account-id>`:

```bash
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
<command> | sed "s/$ACCOUNT_ID/<account-id>/g"
```

Gate C has three groups of checks, run at different times:

| Checks | When | Where |
|---|---|---|
| **R1–R6** (rebuilt) | 2.9 Lab 3, dev up | the clean-room clone, `~/clean-room/aws-devops-platform` |
| **T1–T6** (torn down) | 2.9 Lab 4, the same day as R1–R6 | the clean-room clone; T3 also uses your usual clone, `~/aws-devops-platform` |
| **K1–K4** (costed) | 2.9 Lab 5, **at least 24 hours after 2.9 Lab 1** | your usual clone |

## Gate A: Path complete

You completed modules 2.1–2.8 and passed each one's Self-check (answers in its `solutions/self-check.md`). Write the date you finished each.

## Gate B: Debugging labs 2.1–2.8

For each of modules 2.1 to 2.8, paste the debugging lab's **"Done when"** commands and their output, plus one sentence per cause explaining why it broke. For 2.3 and 2.4, whose "Done when" includes a green re-run on GitHub, add a screenshot of that run, saved in `docs/`.

If you didn't keep an output, re-run that debugging lab. Most of them need dev up: do them in 2.9 Lab 3, after R1–R6, from your usual clone (`~/aws-devops-platform`, not the clean-room clone), and end each with its own teardown step.

## Gate C: Rebuilt, torn down, costed

### Rebuilt (R1–R6): run during 2.9 Lab 3, with dev up

From the clean-room clone, in the clean shell, after following only your README to bring dev up:

```bash
cd ~/clean-room/aws-devops-platform

# R1: this is a fresh clone of main, with nothing changed locally
pwd                                                  # expect: <your home folder>/clean-room/aws-devops-platform
git log -1 --format='%h %s'; git status --short | wc -l
# expect: main's latest commit, then 0
[ "$(git rev-parse HEAD)" = "$(git ls-remote origin refs/heads/main | cut -f1)" ] && echo "same as GitHub"
# expect: same as GitHub

# R2: main's latest commit is what dev is running
TAG="sha-$(git rev-parse HEAD | cut -c1-12)"; echo "$TAG"
./scripts/verify_deploy.sh dev "$TAG"; echo "exit: $?"          # expect: verify: OK, <TAG> is live, exit: 0
ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
curl -s "http://$ALB/version"; echo                              # expect: {"version":"<TAG>"}

# R3: the running task holds exactly the bytes ECR has for that tag
TASK="$(aws ecs list-tasks --cluster orders-dev --service-name orders-api --query 'taskArns[0]' --output text)"
aws ecs describe-tasks --cluster orders-dev --tasks "$TASK" --query 'tasks[0].containers[0].imageDigest' --output text
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag="$TAG" --query 'imageDetails[0].imageDigest' --output text
# expect: the same sha256:… twice

# R4: AWS matches the code (no drift after the rebuild)
./scripts/tf_plan.sh dev >/dev/null 2>&1; echo "plan exit: $?"  # expect: plan exit: 0

# R5: someone gets told when users are hurting
aws cloudwatch describe-alarms --alarm-name-prefix orders-dev --query 'MetricAlarms[].[AlarmName,StateValue]' --output text
# expect: orders-dev-5xx OK, orders-dev-deploy-5xx OK, orders-dev-no-healthy-targets OK (wait out its 10-minute warm-up)
TOPIC="$(terraform -chdir=infra/envs/dev output -raw alerts_topic_arn)"
aws sns list-subscriptions-by-topic --topic-arn "$TOPIC" --query 'Subscriptions[0].SubscriptionArn' --output text | grep -c '^arn:'
# expect: 1 (you clicked the new confirmation link)
aws cloudwatch list-dashboards --dashboard-name-prefix orders-dev --query 'DashboardEntries[].DashboardName' --output text
# expect: orders-dev

# R6: CI can roll out a release, and can't build or delete infrastructure
DEPLOY_ROLE="$(aws iam get-role --role-name gha-deploy --query Role.Arn --output text)"
SERVICE="arn:aws:ecs:us-east-1:$(aws sts get-caller-identity --query Account --output text):service/orders-dev/orders-api"
aws iam simulate-principal-policy --policy-source-arn "$DEPLOY_ROLE" --action-names ecs:UpdateService \
  --resource-arns "$SERVICE" --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
aws iam simulate-principal-policy --policy-source-arn "$DEPLOY_ROLE" \
  --action-names ec2:CreateVpc iam:CreateRole elasticloadbalancing:DeleteLoadBalancer \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
# expect: ecs:UpdateService allowed; then all three implicitDeny
```

Also record, in the evidence file:

- the clock time you started (fresh clone) and the time R2 first passed;
- your **rebuild log**: every place the README was wrong, unclear or missing a step, and what you added. "None" is allowed, but be honest: most first rebuilds find two or three.

### Torn down (T1–T6): run during 2.9 Lab 4, the same day

Do the module's debugging lab **before** these checks, so T4 also proves its leftover is gone. If you re-ran 2.1's debugging lab for Gate B, finish 2.1's own teardown first: T5 checks it.

```bash
cd ~/clean-room/aws-devops-platform
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"; echo "${#ACCOUNT_ID} digits"   # expect: 12 digits

# T1: one command takes dev down, and proves it
./scripts/teardown.sh dev 2>&1 | tail -3; echo "exit: ${PIPESTATUS[0]}"   # PIPESTATUS[0] = teardown.sh's exit code ($? would be tail's)
# expect: check_tags: nothing tagged env=dev left in us-east-1, then exit: 0

# T2: dev is really gone, including what tags can't find
./scripts/env_is_up.sh dev                                                                   # expect: up=false
aws cloudwatch describe-alarms --alarm-name-prefix orders-dev --query 'length(MetricAlarms)' --output text   # expect: 0
aws cloudwatch list-dashboards --dashboard-name-prefix orders-dev --query 'length(DashboardEntries)' --output text   # expect: 0
aws sns list-topics --query "length(Topics[?ends_with(TopicArn, ':orders-dev-alerts')])" --output text       # expect: 0
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/"                                                     # expect: terraform.tfstate only (an error here = wrong bucket: stop and check)
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/" | grep -c tflock                                    # expect: 0

# T3: only the long-lived resources are kept, and they match their code
#     (the sed turns each ARN into just its resource type: repository, role, bucket …, so the list is easy to read)
aws resourcegroupstaggingapi get-resources --tag-filters Key=course,Values=aws-devops-platform Key=phase,Values=1 \
  --query 'ResourceTagMappingList[].ResourceARN' --output text | tr '\t' '\n' | sed 's/.*:\([a-z-]*\)\/.*/\1/; s/^arn:aws:s3:::.*/bucket/' | sort
# expect: bucket and repository, possibly oidc-provider and role; nothing else
aws iam list-roles --query "Roles[?starts_with(RoleName,'gha-')].RoleName" --output text    # expect: gha-deploy gha-plan
terraform -chdir="$HOME/aws-devops-platform/infra/bootstrap" plan -input=false -detailed-exitcode >/dev/null; echo "plan exit: $?"
# expect: plan exit: 0   (bootstrap's state is on your computer, in your usual clone: see 2.9's concepts)

# T4: nothing that bills while idle, in ANY region
for r in $(aws ec2 describe-regions --query 'Regions[].RegionName' --output text); do
  aws ec2 describe-instances --region "$r" --filters Name=instance-state-name,Values=pending,running,stopping,stopped \
    --query 'Reservations[].Instances[].InstanceId' --output text | sed "s/^/$r instance /"
  aws ec2 describe-addresses --region "$r" --query 'Addresses[].PublicIp' --output text | sed "s/^/$r elastic-ip /"
  aws ec2 describe-nat-gateways --region "$r" --filter Name=state,Values=pending,available \
    --query 'NatGateways[].NatGatewayId' --output text | sed "s/^/$r nat /"
  aws ec2 describe-volumes --region "$r" --filters Name=status,Values=available \
    --query 'Volumes[].VolumeId' --output text | sed "s/^/$r unattached-volume /"
  aws elbv2 describe-load-balancers --region "$r" \
    --query 'LoadBalancers[].LoadBalancerName' --output text | sed "s/^/$r load-balancer /"
done
# expect: no output

# T5: nothing left from Phase 0 or from 2.1's by-hand service
aws resourcegroupstaggingapi get-resources --tag-filters Key=course,Values=aws-devops-platform Key=phase,Values=0 \
  --query 'ResourceTagMappingList[].ResourceARN' --output json                               # expect: []
aws s3api list-buckets --query "Buckets[?starts_with(Name,'p0-')].Name" --output json        # expect: []
aws ecs describe-clusters --clusters orders-byhand --query "clusters[?status=='ACTIVE'].clusterName" --output text
# expect: no output

# T6: the account's safety nets from 0.0 are still in place
aws iam get-account-summary --query 'SummaryMap.[AccountMFAEnabled,AccountAccessKeysPresent]' --output text   # expect: 1	0
ME="$(aws sts get-caller-identity --query Arn --output text | cut -d/ -f2)"
aws iam list-access-keys --user-name "$ME" --query 'AccessKeyMetadata[].AccessKeyId' --output json         # expect: []
aws budgets describe-budgets --account-id "$ACCOUNT_ID" --query 'Budgets[].BudgetName' --output text       # expect: at least one name
aws cloudwatch describe-alarms --query "MetricAlarms[?Namespace=='AWS/Billing'].AlarmName" --output text   # expect: at least one name
```

**If T1 or T2 fails:** run `./scripts/teardown.sh dev` again, then all of T1–T6. **If T4 prints a line,** find out what made it (the region and the type say a lot) and delete it, then re-run T4. **If T3 lists something you've just deleted,** wait 15 minutes and re-run: the tag list lags behind deletes. If it's still there, check it directly; direct checks decide.

### Costed (K1–K4): run during 2.9 Lab 5, at least 24 hours after Lab 1

From your usual clone, with `FROM` = the first day of the month you started 2.1 (the date you used for the backfill in Lab 1) and `TO` = today:

```bash
cd ~/aws-devops-platform
FROM=2026-12-01            # yours: YYYY-MM-01, the month you started 2.1
TO="$(date -u +%F)"        # today; Cost Explorer counts up to the day before
SUM=~/aws-devops-course/phases/phase-2/09-phase-2-gate/labs/cost/sum_groups.py

# K1: the course's tags are active cost allocation tags
aws ce list-cost-allocation-tags --tag-keys course phase env --query 'CostAllocationTags[].[TagKey,Status]' --output text
# expect: three lines, each Active

# K2: the backfill reached back to when Phase 2 started
aws ce list-cost-allocation-tag-backfill-history --query 'sort_by(BackfillRequests,&RequestedAt)[-1].[BackfillFrom,BackfillStatus]' --output text
# expect: your FROM date, and SUCCEEDED (PROCESSING = not done yet: wait and re-run; it can take more than a day)

# K3: what Phase 2 cost, by phase tag
aws ce get-cost-and-usage --time-period "Start=$FROM,End=$TO" --granularity MONTHLY --metrics UnblendedCost \
  --group-by Type=TAG,Key=phase --output json | python3 "$SUM"
# expect: lines for phase$2, phase$1 and phase$ (untagged), each with a USD amount, then a TOTAL line
#   (Cost Explorer calls the untagged group phase$; sum_groups.py adds "(untagged)" to make it easy to spot)

# K4: what dev cost, by service
aws ce get-cost-and-usage --time-period "Start=$FROM,End=$TO" --granularity MONTHLY --metrics UnblendedCost \
  --filter '{"Tags":{"Key":"env","Values":["dev"]}}' --group-by Type=DIMENSION,Key=SERVICE --output json | python3 "$SUM"
# expect: a few services (Elastic Load Balancing, Elastic Container Service, CloudWatch …) and a TOTAL line
```

Plus **`docs/cost.md`** in your repo, filled in from the template in 2.9's `labs/templates/`: K3 and K4's numbers, what Phase 2 really cost compared with the course's estimates, what's in the untagged group and why, and what dev costs per day while it's up.

Each `get-cost-and-usage` call costs about USD 0.01. If K3 shows only `phase$ (untagged)`, or K4 prints `no cost groups`: Cost Explorer isn't grouping by your tags yet (less than 24 hours since activation, or the backfill is still processing). Wait, and run it again.

**Gate C pass threshold:** R1–R6, T1–T6 and K1–K4 all match their `expect` lines; R1–R6 and T1–T6 are from the same day; the start time, R2 time and rebuild log are recorded; `docs/cost.md` is complete.

## Gate D: Written explanations, decisions and summary

All of it **in your own words**. Notes are allowed; copied or AI-written text is not.

### Explanations (in `docs/phase-2-evidence.md`)

#### E1: A release, end to end (200–300 words). Maps to 2.3, 2.5, 2.6.

From merging a pull request to users getting the new version on dev. Cover:

1. what `publish` does, and why an image is never rebuilt for a release;
2. how the new image reaches dev, and why nothing happens if dev is down;
3. what blue/green does with the two target groups and the test listener;
4. where a person approves;
5. the two ways a bad release rolls back without anyone typing a rollback command.

#### E2: Terraform with more than one pair of hands (150–250 words). Maps to 2.2, 2.4.

Cover:

1. why dev's state lives in S3 with a lock file;
2. what the lock protects against, and what to do if one is left behind;
3. why CI uses two roles: `gha-plan` for pull requests and drift checks, `gha-deploy` for `main`;
4. how drift is found and fixed.

Use one real moment from your Phase 2 as the example.

#### E3: Knowing users are hurting (150–250 words). Maps to 2.7, 2.8.

Cover:

1. your two SLOs, and what the error budget means;
2. what each of the two alarms that email you watches (`orders-dev-5xx`, `orders-dev-no-healthy-targets`), and why `orders-dev-no-healthy-targets` adds up both target groups;
3. the order you answer an incident in, with one thing your 2.8 incident report changed.

### Decision records (in `docs/adr/`)

Five **architecture decision records** (ADRs), one per decision below, each with **Status, Context, Options considered** (at least two), **Decision** and **Consequences** (good and bad), in 150–400 words. Use the template in 2.9's `labs/templates/`.

| File | Decision |
|---|---|
| `docs/adr/0001-public-subnets-no-nat.md` | Tasks in public subnets with public IPs and security groups, no NAT Gateway |
| `docs/adr/0002-single-dev-environment.md` | One `dev` environment, brought up and torn down each sitting |
| `docs/adr/0003-ecs-native-blue-green.md` | ECS-native blue/green with a person's approval, not rolling-only or CodeDeploy |
| `docs/adr/0004-oidc-not-access-keys.md` | GitHub OIDC with two roles, not stored access keys |
| `docs/adr/0005-remote-state-s3-lockfile.md` | Terraform state in S3 with native locking (`use_lockfile`), and bootstrap's state kept local |

### Phase 2 summary (`docs/phase-2-summary.md`)

One page that you could hand to an interviewer or a new teammate: the template is in 2.9's `labs/templates/`. It must have: what the system does (two or three sentences); an architecture diagram (text or an image) showing the request path and the release path; how a release reaches users; how you know it's healthy; what it costs per day while up and per month while down (from `docs/cost.md`); how to rebuild it and tear it down (a link to the README section); and what it deliberately doesn't do yet.

### README

`README.md` has a **Rebuild from scratch** section that took you, in the clean-room rebuild, from an empty folder to R2. It names what must already exist (bootstrap, the three GitHub secrets, tools and versions), every command in order, how to approve the first deployment, how to check it worked, and how to tear down.

**Scoring:**

- **E1–E3:** each scores **0, 1 or 2** against the rubric in `/solutions/assessments/phase-2-exit-gate-key.md` (not linked from the course pages).
- **ADRs:** each passes or fails against the ADR checklist in the same file.
- **Summary and README:** each passes or fails against its checklist there.

Self-grading is allowed if you quote the sentence that earns each point; a mentor grades instead if you have one.

**Gate D pass threshold:**

- every explanation scores at least **1**, and the total is at least **5 out of 6**;
- all five ADRs pass;
- the summary passes;
- the README passes.

**Routing on failure** (each repeat clean-room rebuild costs about USD 0.10–0.15 of dev time):

- **An explanation below threshold:** re-read the Concepts of the module(s) in its "Maps to" column, and rewrite only that explanation, after at least 24 hours: a day's gap shows the idea stuck, not just the wording.
- **An ADR that fails:** rewrite only that ADR. The checklist says what's missing.
- **The README fails** (or the rebuild needed help it doesn't give): fix it, then repeat the clean-room rebuild (R1–R6, T1–T6) with the new version.

Parts that already passed still count.

## Gate result

| A | B | C | D | Result |
|---|---|---|---|---|
| ✅ | ✅ | ✅ | ✅ | **Phase 2 passed. Phase 3 unlocked.** Record the date in your evidence file. |
| any ❌ | | | | Fix only the failing part, then re-check that part. A failed R or T check means a new clean-room rebuild. A failed K check means waiting for Cost Explorer, then running K1–K4 again. |

**Deliverables:** merged to `main` of `aws-devops-platform`:

- `docs/phase-2-evidence.md`;
- `docs/cost.md`;
- `docs/adr/0001` to `0005`;
- `docs/phase-2-summary.md`;
- the screenshots for 2.3 and 2.4;
- the updated `README.md`.

---

## Last verified

- **Drafted:** 2026-12-16.
- **Run by a human end to end:** ❌ not yet.
- **Commands:** Cost Explorer operations and parameters (`list-cost-allocation-tags --tag-keys`, `list-cost-allocation-tag-backfill-history`, `get-cost-and-usage --filter/--group-by`) checked against the AWS CLI 2.33.14 service model; the rest as used in modules 1.6, 2.2–2.8. `sum_groups.py` tested against sample `get-cost-and-usage` responses, not a real one. No real-account run.
