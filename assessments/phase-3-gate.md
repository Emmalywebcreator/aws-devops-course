# Phase 3 exit gate: course completion (module 3.6)

The course is complete when **all four** parts pass:

- **A:** path complete.
- **B:** debugging labs.
- **C:** rebuilt, broken on purpose, recovered, torn down and costed.
- **D:** decisions, explanations and presentation.

Module [3.6](../phases/phase-3/06-capstone/module.md) walks you through collecting the evidence. Put everything in **`docs/phase-3-evidence.md`** in your `aws-devops-platform` repo (template in 3.6's `labs/templates/`).

Before pasting any command output, replace your 12-digit AWS account ID with `<account-id>`:

```bash
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
<command> | sed "s/$ACCOUNT_ID/<account-id>/g"
```

| Checks | When | Where |
|---|---|---|
| **R1–R6** (rebuilt) | 3.6 Lab 3, dev and staging up | the clean-room clone, `~/clean-room/aws-devops-platform` |
| **F1–F2** (broken and recovered) | 3.6 Labs 4–5, over one or more sittings | your usual clone |
| **T1–T4** (torn down) | the end of 3.6, after the last sitting that brings anything up | your usual clone |
| **K1** (costed) | 3.6 Lab 7, at least 24 hours after the last bring-up | your usual clone |
| **H1–H3** (HTTPS) | **only if you did the optional HTTPS track** (3.6 Lab 6) | your usual clone |

## Gate A: Path complete

You completed modules 3.1–3.5 and passed each one's Self-check (answers in its `solutions/self-check.md`). Write the date you finished each.

## Gate B: Debugging labs 3.1–3.5

For each of modules 3.1 to 3.5, paste the debugging lab's **"Done when"** commands and their output, plus the incident note (3 lines, or 2.8's `docs/incidents/TEMPLATE.md`). If you didn't keep an output, re-run that lab (each needs its environment up: budget the time and cost its module states).

## Gate C: Rebuilt, broken on purpose, recovered, torn down, costed

### Rebuilt (R1–R6): 3.6 Lab 3, with dev and staging up

From the clean-room clone, in a clean shell (2.9 Lab 3), after following only your README:

```bash
cd ~/clean-room/aws-devops-platform
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

# R1: a fresh clone of main, nothing changed locally
git log -1 --format='%h %s'; git status --short | wc -l                        # expect: main's latest commit, then 0
[ "$(git rev-parse HEAD)" = "$(git ls-remote origin refs/heads/main | cut -f1)" ] && echo "same as GitHub"   # expect: same as GitHub

# R2: dev runs main's latest build
TAG="sha-$(git rev-parse HEAD | cut -c1-12)"
./scripts/verify_deploy.sh dev "$TAG"; echo "exit: $?"                          # expect: verify: OK, <TAG> is live, exit: 0

# R3: staging runs exactly its promoted release (same bytes as ECR's)
REL="$(sed -E 's/.*"(.*)".*/\1/' infra/envs/staging/release.auto.tfvars)"; echo "$REL"   # a v… release
./scripts/verify_deploy.sh staging "$REL"; echo "exit: $?"                     # expect: verify: OK, <REL> is live, exit: 0
TASK="$(aws ecs list-tasks --cluster orders-staging --service-name orders-api --query 'taskArns[0]' --output text)"
aws ecs describe-tasks --cluster orders-staging --tasks "$TASK" --query 'tasks[0].containers[0].imageDigest' --output text
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag="$REL" --query 'imageDetails[0].imageDigest' --output text
# expect: the same sha256:… twice

# R4: every env matches its code; prod exists only as a plan
for e in dev staging prod; do ./scripts/tf_plan.sh "$e" >/dev/null 2>&1; echo "$e plan exit: $?"; done
# expect: dev plan exit: 0, staging plan exit: 0, prod plan exit: 2 (a full build: prod is never applied)
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/prod/"                    # expect: no output

# R5: both running envs can wake a person (2.8) and page on burn rate (3.3)
aws cloudwatch describe-alarms --alarm-name-prefix orders- --alarm-types MetricAlarm CompositeAlarm \
  --query '[MetricAlarms[?starts_with(AlarmName,`orders-dev`)||starts_with(AlarmName,`orders-staging`)].[AlarmName,StateValue], CompositeAlarms[].[AlarmName,StateValue]][]' \
  --output text | sort
# expect: for dev AND staging: -5xx, -deploy-5xx, -no-healthy-targets, the four -burn-* and the two -slo-* composites, all OK
for e in dev staging; do
  T="$(terraform -chdir=infra/envs/$e output -raw alerts_topic_arn)"
  aws sns list-subscriptions-by-topic --topic-arn "$T" --query 'Subscriptions[0].SubscriptionArn' --output text | grep -c '^arn:'
done
# expect: 1, then 1 (both confirmation emails clicked)

# R6: CI's reach is exactly what the course designed
DEPLOY="$(aws iam get-role --role-name gha-deploy --query Role.Arn --output text)"
PLAN="$(aws iam get-role --role-name gha-plan --query Role.Arn --output text)"
SVC="arn:aws:ecs:us-east-1:${ACCOUNT_ID}:service/orders"
aws iam simulate-principal-policy --policy-source-arn "$DEPLOY" --action-names ecs:UpdateService \
  --resource-arns "${SVC}-dev/orders-api" "${SVC}-staging/orders-api" \
  --query 'EvaluationResults[].[EvalResourceName,EvalDecision]' --output text
# expect: …orders-dev/orders-api allowed, …orders-staging/orders-api implicitDeny  (CI deploys dev only)
aws iam simulate-principal-policy --policy-source-arn "$PLAN" --action-names s3:GetObject s3:PutObject \
  --resource-arns "arn:aws:s3:::tfstate-${ACCOUNT_ID}-us-east-1/envs/staging/terraform.tfstate" \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
# expect: s3:GetObject allowed, s3:PutObject implicitDeny  (PR plans read state, never write it)
```

Also record: the start time, the time R2 and R3 first passed, and your **rebuild log** (every README gap, and what you added).

### Broken on purpose and recovered (F1–F2): 3.6 Labs 4–5

- **F1, the failure-test matrix.** `docs/failure-matrix.md` (template in 3.6) with **at least 8 scenarios run for real**. Each row: how you caused it; what detected it, and when; who or what was told; how it recovered (by itself, or what you did); and the minutes from cause to detection, and from detection to recovery.
  - **Required rows:** bad release, task crash, error spike, high latency, infrastructure drift, deleted secret, vulnerable dependency, lost state.
  - **Optional row:** wrong certificate (HTTPS track).
  - A row where **nothing detected it** is a valid, valuable result: say so, and add what would.
- **F2, the recovery drill** (3.6 Lab 5): paste the commands and output that show:
  - the state object's versions;
  - the plan after the state was lost (wants to create);
  - the restore;
  - the plan after the restore (`No changes`).

  Plus **`docs/recovery.md`**: for each thing that holds state (Terraform state, images, secrets, configuration, DNS and certificates if HTTPS), where it lives, how it's backed up, and the exact restore command.

### Torn down (T1–T4): the end of 3.6

```bash
cd ~/aws-devops-platform

# T1: both envs down, each proven by its own teardown
./scripts/teardown.sh staging 2>&1 | tail -2; echo "exit: ${PIPESTATUS[0]}"     # expect: … nothing tagged env=staging left …, exit: 0
./scripts/teardown.sh dev 2>&1 | tail -2; echo "exit: ${PIPESTATUS[0]}"         # expect: … nothing tagged env=dev left …, exit: 0

# T2: nothing that bills, in any region, tagged or not (3.6's cost_report.py)
python3 scripts/cost_report.py --leftovers; echo "exit: $?"
# expect: cost_report: nothing left that bills, in <N> regions (bootstrap kept on purpose), exit: 0

# T3: the drill's and the debugging lab's leftovers are gone
aws ssm get-parameter --name /aws-devops-platform/state-drill 2>&1 | grep -c ParameterNotFound    # expect: 1
aws secretsmanager list-secrets --include-planned-deletion --query "SecretList[?starts_with(Name,'orders/')].Name" --output text   # expect: no output
git branch -a --list '*hotfix-candidate*'                                                         # expect: no output

# T4: the account's safety nets are still on (0.0)
aws iam get-account-summary --query 'SummaryMap.[AccountMFAEnabled,AccountAccessKeysPresent]' --output text   # expect: 1	0
aws budgets describe-budgets --account-id "$ACCOUNT_ID" --query 'Budgets[].BudgetName' --output text           # expect: at least one name
```

### Costed (K1): at least 24 hours after the last bring-up

```bash
python3 scripts/cost_report.py --from <the first day of the month you started 3.1>
# expect: cost by env (env$dev, env$staging, …, env$ (untagged)) and by phase, each with a TOTAL
```

Plus the **Phase 3** section of `docs/cost.md`:

- a per-environment table (dev, staging, prod if it ever ran);
- the cost per day of each while up;
- the account per month with everything down (bootstrap, and the domain and hosted zone if you did the HTTPS track);
- what you'd cut first at ten times the traffic.

### HTTPS (H1–H3): only if you did the optional HTTPS track

With dev up and `domain_name` set:

```bash
URL="$(terraform -chdir=infra/envs/dev output -raw app_url)"; echo "$URL"        # expect: https://dev.<your domain>
curl -fsS "$URL/health"; echo                                                     # H1 expect: {"status":"ok"} (a trusted certificate: curl checks it)
curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' "http://${URL#https://}/health"   # H2 expect: 301 https://dev.<domain>/health (possibly with :443)
echo | openssl s_client -connect "${URL#https://}:443" -servername "${URL#https://}" 2>/dev/null \
  | openssl x509 -noout -subject -enddate                                         # H3 expect: subject CN = dev.<domain>, and a date months away
```

**Gate C pass threshold:**

- R1–R6 from one day;
- F1 with at least 8 real rows, including all eight required ones;
- F2 complete, and `docs/recovery.md` covering every state holder;
- T1–T4 and K1 match their `expect` lines;
- `docs/cost.md` has its Phase 3 section;
- H1–H3 match, if you did the HTTPS track (it's optional: not doing it doesn't fail the gate).

## Gate D: Decisions, explanations, presentation

All in your own words. Notes are allowed; copied or AI-written text is not.

### The audit (`docs/audit.md`)

`docs/audit.md`, from 3.6 Lab 1: every row labelled honestly with one of:

- **implemented and tested** (with the evidence);
- **implemented, not fully tested**;
- **designed, not implemented**;
- **planned**.

Every gap gets a GitHub issue, and the issue number goes in the table.

### Decision records (`docs/adr/0006`–`0009`)

Four more ADRs, in 2.9's format (Status, Context, at least two Options, Decision, Consequences good **and** bad), 150–400 words each:

| File | Decision |
|---|---|
| `0006-environments-and-promotion.md` | A directory per env, identical code, prod as a plan, promotion of releases through a file (3.1) |
| `0007-secrets-outside-state.md` | Secrets Manager for the API key, with the value kept out of Terraform state and the repo (3.2) |
| `0008-burn-rate-alerting.md` | Paging on multi-window burn rate from load-balancer metrics, not thresholds or logs (3.3) |
| `0009-ecs-over-eks.md` | ECS on Fargate for this service, rather than EKS (3.4), and where Ansible would fit instead (3.5) |

Optional: `0010-https.md` if you did the HTTPS track.

### Explanations (in `docs/phase-3-evidence.md`)

#### E1: From a merged change to production (200–300 words). Maps to 3.1, 3.3.

Cover:

1. how the three environments stay identical, and what may differ;
2. how state is kept apart, and who (person or role) may change each env;
3. how a release is promoted, and why it's a release tag, not a build;
4. what a reviewer sees on the promotion PR;
5. what can block it (the error budget).

#### E2: Security in the pipeline (150–250 words). Maps to 3.2.

Cover:

1. what each scanner catches that the others can't;
2. what policy-as-code adds;
3. how the API key gets from Secrets Manager into the app, and why its value is never in state or the repo;
4. one thing your pipeline still doesn't catch.

#### E3: ECS, Kubernetes and Ansible (150–250 words). Maps to 3.4, 3.5.

Cover:

1. map three things you run on ECS to their Kubernetes equivalents, and one ECS feature plain Kubernetes doesn't have;
2. when you'd choose EKS for this project, and what it would cost;
3. what Ansible is for, and why the containers here don't need it.

### README (the 11-part structure, 3.6 Lab 7)

The top half (parts 1–4) is for anyone; the bottom half is for engineers. Every feature carries one of the audit's four labels.

### Demo video (under 5 minutes)

A screen recording following 3.6's demo script:

- the architecture;
- a pull request with its checks;
- a release with blue/green and approval;
- a failure, its alarm, and the recovery (a rollback or the runbook fix);
- the bill, the prod plan and the teardown.

Link it in the README (unlisted is fine).

### Mock review (30 minutes)

With a peer, a mentor or the camera: play or present the demo (5 minutes), a few minutes of follow-up on it, then about 20 minutes of questions. The reviewer picks about 8 from 3.6's mock-review list, at least one per group, or picks at random. Answer without notes. Record in the evidence file:

- who reviewed it (or the recording's link);
- the date;
- each question you couldn't answer well, now on your study list with what you'll read.

**Scoring:**

- **E1–E3** score **0, 1 or 2** each against `/solutions/assessments/phase-3-exit-gate-key.md` (not linked from the course pages).
- **ADRs, audit, README, video and mock review** each pass or fail against their checklists in the same file.

Self-grading is allowed if you quote the sentence (or the video timestamp) that earns each point; a mentor grades instead if you have one.

**Gate D pass threshold:**

- every explanation scores at least **1**, and the total is at least **5 out of 6**;
- all four ADRs pass;
- the audit, README, video and mock review each pass.

**Routing on failure:**

- **An explanation below threshold:** re-read the Concepts of the modules it maps to, and rewrite it after at least 24 hours.
- **An ADR, the audit or the README:** fix what its checklist says is missing.
- **The video:** re-record only the segments its checklist marks.
- **The mock review:** study the listed questions, then repeat the review with new questions from the same list.

Parts that already passed still count.

## Gate result

| A | B | C | D | Result |
|---|---|---|---|---|
| ✅ | ✅ | ✅ | ✅ | **Course complete.** Record the date in your evidence file, and in your README. |
| any ❌ | | | | Fix only the failing part, then re-check that part. A failed R check means a new clean-room rebuild; a failed T check, another teardown and T1–T4; a failed K check, waiting for Cost Explorer. |

**Deliverables:** merged to `main` of `aws-devops-platform`:

- `docs/phase-3-evidence.md`;
- `docs/audit.md`;
- `docs/failure-matrix.md`;
- `docs/recovery.md`;
- `docs/cost.md` (with its Phase 3 section);
- `docs/adr/0006`–`0009`;
- the README;
- the demo video link.

---

## Last verified

- **Drafted:** 2026-12-16.
- **Run by a human end to end:** ❌ not yet.
- **Commands:**
  - checked against the AWS CLI 2.33.14 service model and the scripts they call (`verify_deploy.sh`, `tf_plan.sh`, `teardown.sh`, `cost_report.py`);
  - `cost_report.py` tested with pytest against a faked AWS CLI;
  - no real-account run;
  - the R5 alarm list and the R6 simulations follow the Phase 2 and Phase 3 reference IAM and Terraform, not a live account.
