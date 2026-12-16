# Self-check answers · 3.6 Phase 3 capstone

> Not linked from the module. Questions 1–3 are the gate's E1–E3: their rubric and model answers are in `solutions/assessments/phase-3-exit-gate-key.md`. Short versions here.

**1. From a merged change to production.**

- **Identical envs:** all three env directories have identical `main.tf` and `variables.tf`. Only `terraform.tfvars` (size, approval, lab windows, domain) and the state key differ.
- **Separate state:** each env's state is its own object in the bucket.
- **Who may change what:**
  - `gha-deploy` may roll out dev only;
  - `gha-plan` may read every env's state and change nothing;
  - a person applies staging, and prod is only ever planned.
- **Promotion:**
  - a PR changes staging's `release.auto.tfvars` to a `v*` release, the exact image dev ran, kept 30 deep;
  - the PR's plan matrix shows the task-definition change;
  - the promotion gate blocks it while dev's error budget is spent.

**2. Security in the pipeline.**

- **Five scanners, five different problems:**
  - gitleaks: committed secrets;
  - pip-audit: vulnerable packages;
  - bandit: risky code;
  - Trivy: vulnerable OS and library packages in the image;
  - Checkov: insecure Terraform.
- **Policy-as-code** (conftest) adds your own rules, such as an `env` tag on every resource, or no port 22 open to the world.
- **The API key** is a Secrets Manager secret whose value is set with the CLI, so it's never in Terraform state. The task execution role reads it at task start and passes it in as an environment variable.
- **Still not caught, for example:** a malicious but "clean" dependency, a secret pasted into a log line, or an over-broad IAM policy that no rule checks.

**3. ECS, Kubernetes and Ansible.**

- **Mappings:**
  - task definition ↔ pod spec;
  - service ↔ Deployment;
  - target group with health check ↔ Service with a readiness probe;
  - ALB ↔ a `LoadBalancer` Service or an Ingress.
- **What plain Kubernetes lacks:** ECS-native blue/green with a test listener, a person's approval and alarm rollback.
- **Choose EKS** when there are many services, a team that already knows Kubernetes, or a need for portability. It costs about USD 0.10/h for the control plane alone, plus nodes, before anything runs (3.4).
- **Ansible** is for configuring hosts you can't replace with containers (3.5). The containers here are configured at build time and through the task definition.

**4. Both checks.**

- **Tags alone** miss untagged or hand-made resources, and anything in another region: 2.9's Elastic IP in `us-west-2`, or the Classic Load Balancer Kubernetes made in 3.4.
- **Direct checks alone** miss billable things that aren't on their list but are tagged: a Secrets Manager secret, an alarm, an SSM parameter. (Dashboards can't be tagged at all, which is why the script checks them directly.)
- Each catches what the other can't. When they disagree, the direct check decides.

**5. A deleted state file.**

- **What's in the bucket:** with versioning, a delete only adds a delete marker; every earlier version is still there (`aws s3api list-object-versions`).
- **The restore:** `aws s3api copy-object --copy-source "$B/$K?versionId=<newest real version>"` (or delete the marker).
- **Why not apply first:** without the state, Terraform thinks nothing exists. `apply` would try to create everything again, fail on names that exist, or build duplicates.

**6. The undetected row.** Usually high latency (`SLOW_MS`): no alarm watches p95.

- **The fix:** a latency SLO burn-rate alarm on `TargetResponseTime` p95, or a log metric filter on `latency_ms > 300`.
- **The cost:** a few alarm metrics, under USD 1 a month per env.

**7. HTTPS.**

- **Why switch on while the env is down:** turning it on moves the production listener rule to the new 443 listener, which replaces the rule. On a running blue/green service, that would pull the rule ECS is shifting traffic with.
- **The redirect:** answers every HTTP request with a `301` to the same address on `https://`, so old links and typed addresses still work.
- **Renewal:** ACM renews DNS-validated certificates by itself while the validation CNAME stays in the hosted zone. Terraform keeps that record.

**8. Your own answer.** It should name the question, your weak answer, and the better one with its source (a module's concepts, an AWS page). Typical weak spots: IAM evaluation order, why OIDC needs no stored key, and what an error budget is *for*.
