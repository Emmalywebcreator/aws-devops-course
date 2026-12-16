# Rubric · Phase 3 exit gate (course completion), Gate D

> Grading rubric for Gate D in `assessments/phase-3-gate.md`. **Not linked from course navigation.**
> E1–E3 score 0 / 1 / 2; ADRs, audit, README, video and mock review pass or fail.
> Pass = every explanation ≥ 1, total ≥ 5/6, all four ADRs pass, and the audit, README, video and mock review pass.
> Self-graders: quote the sentence (or the video timestamp) that earns each point.

**General scoring:**

- **2:** hits every *required* point, correctly, in the learner's own words, about their own system.
- **1:** hits at least half the required points and states nothing dangerously wrong.
- **0:** misses most points, **or** states anything in the "automatic 0" column.

---

## E1 — From a merged change to production (3.1, 3.3)

| Required points | Automatic 0 if it says… |
|---|---|
| The envs share **identical code** (`main.tf`, `variables.tf`); only values (`terraform.tfvars`), the state key and tags differ; prod is **planned on every infra PR, never applied**. | Each env has its own copy of the modules that can differ. |
| **Separate state** per env (its own key); **who may change what**: `gha-deploy` rolls out dev only, `gha-plan` reads every env's state and changes nothing, a person applies staging. | CI applies staging or prod. |
| **Promotion** = a PR changing `release.auto.tfvars` to a **`v*` release** (the exact image dev ran; releases are kept 30 deep, builds only 10). The plan matrix shows the change (`tf_plan.sh` plans the file). | Promotion rebuilds the image for staging. |
| The **promotion gate** blocks the PR while dev's error budget is spent (exit 1), and also when it can't measure (exit 2); the `budget-override` label is the reviewed exception. | |

**Model answer (2/2):**
> All three envs run the same Terraform: their main.tf and variables.tf are identical, and only terraform.tfvars changes, like prod's desired_count of 2 or dev's short burn-rate windows. Each has its own state key in the bucket, so a destroy in staging can't touch dev. CI can roll out dev only: gha-deploy may update the orders-dev service and nothing else. gha-plan may read every env's state to plan it, but can't write anything. Staging is applied by me, and prod is only ever planned, on every pull request that touches infra. To promote, I cut a release of the build dev runs, say v1.2.0, which ECR keeps 30 releases deep, while it keeps builds only 10 deep. Then I open a PR that changes infra/envs/staging/release.auto.tfvars to v1.2.0. Its plan job shows staging's task definition moving to that image, because tf_plan.sh plans the promotion file rather than the running tag. Since 3.6 it also fails if the tag isn't in ECR. The promotion gate runs error_budget.py on dev: if dev spent its budget in the last 7 days, or the script can't measure, the PR is blocked unless a reviewer adds budget-override. After merge, I apply staging, approve the blue/green deployment, and verify_deploy.sh confirms the same digest dev ran.

## E2 — Security in the pipeline (3.2)

| Required points | Automatic 0 if it says… |
|---|---|
| The five scanners and **what each alone catches**: gitleaks (committed secrets), pip-audit (vulnerable packages), bandit (risky code), Trivy (vulnerable OS/libraries in the image), Checkov (insecure Terraform). | One scanner covers everything. |
| **Policy-as-code** (conftest/Rego on the plan JSON) enforces the team's own rules (an `env` tag, no port 22 to the world), reviewed like code. | |
| **The API key**: a Secrets Manager secret whose value is set with the CLI (never in state or the repo); the **task execution role** reads exactly that ARN at task start; the app compares with `hmac.compare_digest`. | The value is in `terraform.tfvars` or Terraform state "but encrypted". |
| **One honest gap**, e.g. malicious-but-clean dependencies, secrets in logs, over-broad IAM, runtime attacks. | "Nothing gets through." |

**Model answer (2/2):**
> Every pull request runs security.yml, and each job stops a different mistake. gitleaks scans the commits for tokens and keys. pip-audit checks every pinned Python package against known vulnerabilities. bandit looks for risky code, like shell=True built from input. Trivy scans the built image for vulnerable OS packages and libraries, the part pip-audit can't see. Checkov checks the Terraform against hundreds of rules. Where a finding is a deliberate choice, like the HTTP listener, there's a skip with the reason in the code. Conftest adds our own rules on top: it runs Rego against the plan, so every resource must carry an env tag and nothing may open port 22 to the internet. The API key lives in Secrets Manager. Terraform creates only the empty secret; I set the value with the CLI, so it's never in state or in Git. The task definition lists the secret's ARN, and the task execution role may read exactly that ARN, so ECS injects ORDERS_API_KEY when the task starts. The app compares keys with hmac.compare_digest. What we still don't catch: a package that's malicious but has no CVE yet, and an IAM policy that's too broad, since no rule checks permissions.

## E3 — ECS, Kubernetes and Ansible (3.4, 3.5)

| Required points | Automatic 0 if it says… |
|---|---|
| **Three correct mappings** (task definition ↔ pod spec; service ↔ Deployment; target group + health check ↔ Service + readiness probe; ALB ↔ `LoadBalancer` Service/Ingress; cluster capacity ↔ nodes). | |
| **One ECS feature plain Kubernetes lacks** here: ECS-native blue/green with test listener, approval and alarm rollback (Kubernetes needs an extra controller). | Kubernetes rolls back a failed rollout by itself. |
| **When EKS** fits (many services, a team that knows Kubernetes, portability) and **its cost** (control plane ≈ USD 0.10/h before nodes; 3.4's per-day figure). | EKS is free / cheaper than ECS for one service. |
| **Ansible** configures long-lived hosts you can't replace with containers (packages, files, systemd), idempotently; the containers here are configured at build time and through the task definition, so they don't need it. | |

**Model answer (2/2):**
> On EKS in 3.4, my task definition became the pod spec inside a Deployment, and the ECS service became the Deployment itself, keeping two pods running. The target group's health check became a readiness probe, so a pod only gets traffic while /health answers. The ALB became a Service of type LoadBalancer, which made AWS create a Classic Load Balancer for me. What plain Kubernetes didn't give me is what ECS does in my releases: blue/green with a test listener, a pause for my approval, and rollback when an alarm fires. Kubernetes only does rolling updates. When a rollout fails, it marks it failed, and I have to run rollout undo myself. I'd choose EKS if we had many services, a team already fluent in Kubernetes, or needed to run on another cloud. For one small API it's poor value: the control plane alone is about USD 0.10 an hour, and my cluster, with its two nodes and load balancer, cost about USD 5.60 a day. Ansible fits machines you keep and change in place. In 3.5 it installed Docker and a systemd unit on two EC2 hosts, and found a manual change on one of them. My containers don't need it: they're built once, configured through the task definition, and replaced instead of changed.

---

## ADR checklist (0006–0009, each pass/fail)

The 2.9 checklist applies: Status and Date; Context about this system; at least two real options with their cost or risk; Decision matching the repo; good **and** bad consequences plus "revisit if"; 150–400 words; nothing wrong about AWS.

| ADR | Options it must weigh | Consequences it must name |
|---|---|---|
| 0006 Environments and promotion | directory per env vs workspaces; promote by file vs rebuild per env vs CI auto-promotion | **Good:** visible env in path and PR, separate state, exact-bytes promotion. **Bad:** duplicated env files kept identical by hand; a person applies staging; releases must be cut first. |
| 0007 Secrets outside state | env var in the task definition vs Secrets Manager with Terraform-set value vs Secrets Manager with CLI-set value (vs SSM Parameter Store SecureString) | **Good:** value never in Git or state; least-privilege read by the execution role. **Bad:** USD 0.40/secret-month; a deleted secret stops new tasks (3.2 incident); the value isn't reproducible from code. |
| 0008 Burn-rate alerting | threshold alarms only vs log-based SLI alarms vs multi-window burn rate on ALB metrics | **Good:** pages scale with traffic and budget; long+short window avoid stale and blip pages. **Bad:** ALB metrics are a proxy for 2.7's log SLI (all paths, includes ELB 5xx); low traffic makes windows noisy; more alarms to pay for. |
| 0009 ECS over EKS (and Ansible's place) | ECS Fargate vs EKS (managed nodes) vs EC2 + Ansible | **Good:** no control-plane cost, native blue/green, less to operate. **Bad:** AWS-only; fewer ecosystem tools; Kubernetes skills practised only in a lab. Ansible: only for hosts that can't be containers. |

## Audit checklist (pass/fail)

- [ ] All twelve areas have a row, with one of the four labels.
- [ ] Every "implemented and tested" row has evidence a reviewer can open.
- [ ] Every other row has a GitHub issue number.
- [ ] At least one honest gap (a perfect audit fails: it means it wasn't strict).
- [ ] "What I'd do next" is ordered, with a reason for the first item.

## README checklist (pass/fail)

- [ ] The 11 parts, in order; parts 1–4 readable in two minutes by a non-engineer.
- [ ] The video link at the top.
- [ ] An architecture diagram with the request path and the release path.
- [ ] Every feature labelled with the audit's labels.
- [ ] A working Rebuild-from-scratch section (proven by R1–R6).
- [ ] Cost per env per day and per month at rest; the teardown command.
- [ ] Limitations stated plainly, with issue links.

## Demo video checklist (pass/fail)

- [ ] Under 5:00.
- [ ] Shows all five segments of the demo script (architecture, a checked PR, a release with approval, a failure with detection and recovery, cost and teardown).
- [ ] The failure is real (a flag or a break), not described.
- [ ] No secrets, account ID or private email visible.
- [ ] Audible narration that explains *why*, not only *what*.

## Mock review checklist (pass/fail)

- [ ] 30 minutes (±5), with a person or recorded; date recorded.
- [ ] About 8 questions, at least one from each of the five groups (or picked at random).
- [ ] Answered without notes.
- [ ] A study list with at least one entry, or a reviewer's note that every answer was strong.

*Status: drafted 2026-12-16 for the Phase 3 gate (course completion).*
