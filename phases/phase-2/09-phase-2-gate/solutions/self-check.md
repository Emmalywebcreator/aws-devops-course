# Self-check answers · 2.9 Phase 2 gate

> Not linked from the module. Questions 1–3 are the gate's E1–E3: their full rubric and model answers are in `solutions/assessments/phase-2-exit-gate-key.md` in the course repo. Short versions here.

**1. A release, end to end.**

- **Publish:** a merge to `main` runs Deploy. `publish` builds the image once, tags it `sha-<12>` and pushes it, through OIDC. A release (`release.yml`) adds a `vX.Y.Z` tag to that **same image**, with no rebuild, so what was tested is what ships.
- **Deploy:** if `env_is_up.sh` says dev is up, `terraform apply` as `gha-deploy` points the task definition at the new image. If dev is down, nothing is deployed: deploying never recreates the environment.
- **Blue/green:** ECS starts the new tasks in the *other* target group and sends test traffic on `:8080`, then pauses (`PAUSE` hook) for up to 15 minutes. A person runs `approve.sh dev continue`; with no decision, it rolls back.
- **Bake:** after approval, users move over, and the old tasks stay for a 5-minute bake.
- **Automatic rollbacks:** the circuit breaker stops a release whose tasks never become healthy, and the deploy alarm `orders-dev-deploy-5xx` (app 5xx ≥ 5/min) moves users back during the bake. `verify_deploy.sh` then fails the run.

**2. Terraform with more than one pair of hands.**

- **Shared state:** state in S3 means every person and every CI run reads and writes the *same* state. Versioning keeps old copies.
- **The lock:** `use_lockfile` writes a `.tflock` object while a plan or apply runs, so two of them can't change the same state at once and corrupt it.
- **A stale lock:** one left by an interrupted run (2.2). First make sure nothing is still running, then `terraform force-unlock <ID>`.
- **Two roles:** `gha-plan` is read-only and trusts pull requests, so unreviewed code can look but never change. `gha-deploy` trusts only `main` and can only roll out a new task definition, never build or delete infrastructure.
- **Drift:** a change made outside Terraform. The PR plan and the daily drift check (`tf_plan.sh`, exit 2) show it; `terraform apply` puts AWS back the way the code says.

**3. Knowing users are hurting.**

- **SLOs:** 99.5% of `/orders` requests don't answer 5xx, and 95% are answered within 300 ms, over a rolling 30 days.
- **Error budget:** the 0.5% and 5% allowed to go wrong. When it runs low, you slow releases down.
- **`orders-dev-5xx`:** adds the app's 5xx and the load balancer's 5xx.
- **`orders-dev-no-healthy-targets`:** adds `HealthyHostCount` over **both** target groups, because each blue/green release moves users to the other one.
- **Incident order:** acknowledge, restore service, find the cause from evidence, write a blameless report within a day.

**4. Clean shell and fresh clone.** They remove different hidden state:

- the **clean shell** removes variables you exported long ago (`TF_VAR_alert_email`, `IMAGE_TAG`, AWS credentials);
- the **fresh clone** removes local files that aren't on GitHub (`.terraform/` with its backend settings, uncommitted edits).

Either alone leaves the other kind in place. **Not tested:** bootstrap (its state is a local file in your usual clone), the GitHub secrets, and your tool installs and AWS profile.

**5. Activation, backfill and their limits.**

- **Activation** makes Cost Explorer group and filter by the key from now on, after its next refresh (up to 24 hours).
- **A backfill** applies the key's active status to past months, back to the first of a month within the last 12.
- **Neither can fix** costs from resources that **weren't tagged** at the time, or costs with no resource behind them (Cost Explorer's own requests, tax). Those stay untagged.

**6. Why a tag check can miss a resource.**

- (a) It only asks one region (`AWS_REGION`).
- (b) It only finds resources carrying the exact tags it filters on, and resources made by hand often have none.

The fix is a direct, read-only check in every region for what bills while idle, as in Gate C's T4: `aws ec2 describe-addresses`, `describe-instances`, `describe-nat-gateways`, `describe-volumes` and `aws elbv2 describe-load-balancers`, in a loop over `aws ec2 describe-regions`.

**7. Consequences.** What the decision makes easier **and** what it makes harder or riskier, plus what would make you revisit it. ADR 0001 makes several things harder:

- every task has a public IP, so the security group is the only barrier between it and the internet: one wrong rule exposes it directly (2.1's and 2.8's labs);
- each public IPv4 address costs USD 0.005/hour;
- the tasks' outbound traffic comes from changing public addresses, which some external services won't allow-list.

**8. `phase$`.** The group of costs whose resources have **no `phase` tag** (key, `$`, empty value). Examples, depending on the account:

- Cost Explorer's own API requests;
- tax;
- resources made by hand without tags, like the debugging lab's address;
- anything created before the course's tags existed, such as 0.0's billing alarm.

Lab 5 step 2 lists yours by service.
