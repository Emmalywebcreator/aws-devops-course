# Rubric · Phase 2 exit gate, Gate D

> Grading rubric for Gate D in `assessments/phase-2-gate.md`. **Not linked from course navigation.**
> Score each explanation 0 / 1 / 2; each ADR, the summary and the README pass or fail.
> Pass = every explanation ≥ 1, total ≥ 5/6, all five ADRs pass, the summary passes, the README passes.
> Self-graders: quote the sentence that earns each point you award.

**General scoring:**

- **2:** hits every *required* point, correctly, in the learner's own words, about their own system.
- **1:** hits at least half the required points and states nothing dangerously wrong.
- **0:** misses most points, **or** states anything in the "automatic 0" column.

---

## E1 — A release, end to end (2.3, 2.5, 2.6)

| Required points | Automatic 0 if it says… |
|---|---|
| A merge to `main` runs Deploy: `publish` builds **once**, tags `sha-<12>`, pushes through OIDC; a release (`vX.Y.Z`) is a **second tag on the same image** (same digest), never a rebuild. | A release rebuilds the image from the tag. |
| The image reaches dev through **`terraform apply`** (as `gha-deploy`), and **only if dev is up** (`env_is_up.sh`); deploying never creates the environment. | CI runs `terraform apply` to create dev when it's down. |
| Blue/green: new tasks start in the **other target group**; test traffic on **`:8080`**; ECS **pauses** for a person (`approve.sh dev continue`), and **rolls back** if nobody decides in 15 minutes; then users move, and the old tasks stay for a **5-minute bake**. | |
| Two automatic rollbacks: the **circuit breaker** (new tasks never healthy), and the **deploy alarm** `orders-dev-deploy-5xx` during the bake (users moved back). `verify_deploy.sh` turns the run red. | Rollback means re-running the pipeline with the old commit. |

**Model answer (2/2):**
> When I merge a pull request, the Deploy workflow's publish job gets temporary AWS credentials through OIDC, builds the image once and pushes it as sha- plus the first 12 characters of the merge commit. When I cut a release, release.yml copies that same image's manifest to a new tag like v1.1.0. Nothing is rebuilt, so the digest of v1.1.0 is the digest I tested. Next, the deploy job asks env_is_up.sh whether dev exists. If it doesn't, the run stops: deploying never recreates an environment I tore down. If it does, terraform apply runs as gha-deploy, which can register a task definition and update the one service but can't create or delete infrastructure. ECS then does blue/green. It starts the new task in the target group users aren't on, sends test traffic to it on port 8080, and pauses. I test /version on :8080 and run approve.sh dev continue. If nobody answers within 15 minutes, it rolls back. After approval, users switch over, and the old task stays for a 5-minute bake. Two things roll back a bad release without me. The circuit breaker stops a deployment whose tasks never get healthy. During the bake, orders-dev-deploy-5xx fires if the app returns 5 or more 5xx in a minute, and ECS moves users back. Either way verify_deploy.sh fails, so the run goes red and I know. In my 2.6 drill with ERROR_RATE=0.5, users were back on the old version about two minutes after the alarm.

Sources: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-type-blue-green.html · https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-circuit-breaker.html

## E2 — Terraform with more than one pair of hands (2.2, 2.4)

| Required points | Automatic 0 if it says… |
|---|---|
| Remote state in S3: everyone (people and CI) uses **one** copy; versioning keeps old copies; it isn't on one laptop. | State in S3 means Terraform no longer needs state. |
| The **lock** (`use_lockfile`, a `.tflock` object) stops two plans/applies writing at once; a **stale lock** after an interrupted run is removed with `terraform force-unlock <ID>`, **after** checking nothing is still running. | Delete the state file to clear a lock. |
| Two CI roles: **`gha-plan`** (read-only; trusts pull requests and `main`) so unreviewed code can only look; **`gha-deploy`** (trusts only `main`; can roll out, can't create or delete infrastructure). | |
| **Drift** = AWS changed outside Terraform; found by the PR plan and the daily drift check (`tf_plan.sh` exit 2); fixed with `terraform apply` (or by changing the code if the manual change was right), not by another manual change. One real example from the learner's Phase 2. | Fix drift by editing the state file. |

**Model answer (2/2):**
> Dev's state lives in the tfstate bucket, at envs/dev/terraform.tfstate, so my laptop, the plan job and the deploy job all read the same copy. If it lived on my laptop, CI couldn't deploy, and a lost laptop would mean lost state. The bucket is versioned, so a bad write can be rolled back. use_lockfile makes Terraform write a .tflock object next to the state while it runs. A second plan or apply sees it and waits or fails, instead of two runs writing state at the same time. In 2.2, an apply was killed halfway and left the lock behind. I checked that no run was still going, then removed it with terraform force-unlock and the lock ID from the error. CI has two roles because a pull request is unreviewed code. gha-plan trusts pull requests but can only read, so a malicious branch could at worst read my infrastructure's settings. gha-deploy trusts only main, and can only register task definitions and update the orders-dev service. Drift is AWS no longer matching the code. In the 2.8 drill, someone deleted the security group rule that lets the load balancer reach the tasks. tf_plan.sh exited 2, with a plan to create app_from_alb. I applied, which put the rule back exactly as the code says, and the next plan exited 0.

Sources: https://developer.hashicorp.com/terraform/language/backend/s3 · https://developer.hashicorp.com/terraform/cli/commands/force-unlock

## E3 — Knowing users are hurting (2.7, 2.8)

| Required points | Automatic 0 if it says… |
|---|---|
| The two SLOs with numbers: **99.5%** of `/orders` not 5xx, **95%** within **300 ms**, over **30 days**; the **error budget** is the 0.5% / 5% allowed to fail, and spending it fast means slowing releases. | The SLO is 100% availability. |
| `orders-dev-5xx`: **app 5xx + load-balancer 5xx**, ≥ 5/min, 2 of 3 minutes, emails through SNS. | |
| `orders-dev-no-healthy-targets`: `HealthyHostCount` **summed over both target groups**, because blue/green moves users between them; missing data **breaching**. | It watches one target group because users are always on `orders-dev-tg`. |
| Incident order: **acknowledge → restore service → find the cause from evidence → blameless write-up**; one concrete change from their 2.8 report. | The write-up should name who caused it. |

**Model answer (2/2):**
> My SLOs cover /orders over a rolling 30 days. Availability: 99.5% of requests don't return 5xx. Latency: 95% answer within 300 ms. The error budget is the rest, 0.5% of requests allowed to fail and 5% allowed to be slow. If one bad release spends most of a month's budget, that's the signal to stop shipping features and fix reliability. Two alarms email me through the orders-dev-alerts SNS topic. orders-dev-5xx adds the app's 5xx and the load balancer's own 5xx, so it fires whether the app is failing or nothing is answering, when there are 5 or more in two of three minutes. orders-dev-no-healthy-targets adds HealthyHostCount across both target groups. Every blue/green release moves users to the other group, so watching one would fire falsely after the next release, like the 2.8 debugging lab. Missing data counts as breaching, because no data means no registered tasks at all. When an alarm fires, I note the time, restore service first (roll back or apply the code), then find the cause from evidence using the runbook's three questions, and write a blameless report within a day. My drill report added an action: run the drift check hourly instead of daily, because the deleted rule would otherwise have gone unnoticed for up to a day.

Sources: https://sre.google/sre-book/service-level-objectives/ · https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/alarms-and-missing-data.html

---

## ADR checklist (each of the five: pass/fail)

An ADR **passes** when all of these are true:

- [ ] **Status** and **Date** present.
- [ ] **Context** describes *this* system and its forces (cost, risk, effort, what was known), not a general essay.
- [ ] **At least two real options**, each with its main cost or risk. "Do nothing" counts only if it was really possible.
- [ ] **Decision** is stated in one or two sentences and matches what the repo actually does.
- [ ] **Consequences** include at least one **good** and at least one **bad** (harder, riskier or costlier) consequence, and say what would make you revisit it.
- [ ] 150–400 words, own words, nothing factually wrong about AWS behaviour.

**What each ADR must at least cover** (a reviewer checks these points are present, in any wording):

| ADR | Options it must weigh | Consequences it must name |
|---|---|---|
| 0001 Public subnets, no NAT | public subnets + public IPs vs private subnets + NAT Gateway (and/or VPC endpoints) | **Good:** no NAT charges, about USD 0.045/h + data processing ≈ USD 32+/month per NAT (0.5), and simpler routing. **Bad:** every task is internet-addressable, so the security group is the only barrier; the public IPv4 charge per task. |
| 0002 Single dev environment | one env, up per sitting vs dev + staging (+ prod) always on | **Good:** cost ≈ USD 1.32/day only while up; less to maintain. **Bad:** no place to test a release before "production"; dev's state is the only state; down most of the time. |
| 0003 ECS-native blue/green | rolling only (2.3) vs ECS-native blue/green vs CodeDeploy blue/green | **Good:** test before users see it; a person approves; alarm rollback; the `ECS` deployment controller keeps `update-service` and Terraform task-definition changes working. **Bad:** two target groups, a test listener and an infrastructure role to maintain; a green task costs extra during each release; approvals need a person within 15 minutes. |
| 0004 OIDC, not access keys | long-lived access keys in GitHub secrets vs OIDC with one role vs OIDC with two roles | **Good:** no stored secret to leak; credentials expire within an hour; the trust is limited by `sub` (main vs pull requests). **Bad:** setting up trust policies correctly is fiddly (2.4's debugging lab); renaming the repo breaks the trust; the roles must be changed by hand from bootstrap. |
| 0005 S3 state with `use_lockfile`; bootstrap local | local state vs S3 with DynamoDB locking vs S3 with native lock file | **Good:** shared, versioned, encrypted state; locking without a DynamoDB table. **Bad:** a stale lock needs `force-unlock`; **bootstrap's own state is local** (the bucket can't hold its own creation state at first), so bootstrap can only be changed from one computer and is lost with it. Revisit: migrate bootstrap's state into the bucket. |

## Summary checklist (pass/fail)

- [ ] What it is, in two or three sentences.
- [ ] A diagram showing **both** the request path (user → ALB → target group → task in a public subnet) and the release path (PR → CI → merge → ECR → apply → blue/green → approval).
- [ ] How a release reaches users, including where a person decides and the automatic rollbacks.
- [ ] How health is known: SLOs, alarms, dashboard, runbook.
- [ ] Cost per day while up and per month while down, from `docs/cost.md` (real numbers).
- [ ] Rebuild and teardown, with a link to the README.
- [ ] At least three things it deliberately doesn't do yet, each with why.
- [ ] Fits on about one page; written for someone who has never seen the repo.

## README checklist (pass/fail)

The **Rebuild from scratch** section:

- [ ] Names what must already exist: bootstrap (and that its state is local), the three secrets, an image of `main`, with a way to check each.
- [ ] Tools with exact versions.
- [ ] The new-terminal lines, including the credentials export and `TF_VAR_alert_email`.
- [ ] How to choose and check the image tag.
- [ ] `init` with `-backend-config`, then `plan` and `apply`.
- [ ] The approval step and the subscription confirmation.
- [ ] Checks with expected output.
- [ ] Teardown, with what success looks like.
- [ ] Every row of the learner's rebuild log is now covered.

*Status: drafted 2026-12-16 for the Phase 2 gate.*
