---
phase: "phase-3"
moduleId: "3.2"
title: "DevSecOps: scanning, secrets and policy-as-code"
goal: "Make the `aws-devops-platform` pipeline refuse leaked secrets, vulnerable dependencies and images, and unsafe infrastructure \u2014 then move the app's API key into AWS Secrets Manager and recover from a real secrets outage."
timeEstimate: "6.5-8.5h"
costEstimate: "<$0.25"
costAssumptions: "us-east-1, on-demand, no free tier assumed; dev ≈ USD 0.055/h + monitoring USD 3.50/month (Phase 2 contract §6, author's figures 2026-11-17, not yet checked); Secrets Manager USD 0.40/secret-month (author's figure 2026-11-17, not yet checked); if you skip teardown ≈ $1.45/day"
lastVerified: null
prerequisites: ["0.6", "2.9", "3.1"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "gitleaks": "8.30.1"
  "pip-audit": "2.10.1"
  "bandit": "1.9.4"
  "trivy": "0.76.2"
  "checkov": "3.4.5"
  "conftest": "0.71.1"
  "terraform": "1.17.2"
  "hashicorp/aws": "6.75.0"
  "aws-cli": "2.34.49"
  "python": "3.12.16"
  "runner": "ubuntu-24.04"
  "actions/checkout": "v7"
  "aws-actions/configure-aws-credentials": "v6"
  "hashicorp/setup-terraform": "v4"
  "actions/setup-python": "v7"
---

# Phase 3 · Module 3.2 — DevSecOps: scanning, secrets and policy-as-code

## 1. Goal

Make the `aws-devops-platform` pipeline refuse leaked secrets, vulnerable dependencies and images, and unsafe infrastructure — then move the app's API key into AWS Secrets Manager and recover from a real secrets outage.

## 2. Prerequisites

- **Gates:** [Phase 0 exit gate](../../../assessments/gate-rules.md#part-2-the-phase-0-exit-gate-module-06) passed **and the [Phase 2 gate](../../../assessments/phase-2-gate.md) passed** (repo matches [the Phase 2 exit contract](../../phase-2/CONTRACT.md)).
- **Modules:** [3.1 Multi-environment Terraform](../01-multi-env-terraform/module.md) (this module uses `infra/envs/dev`, its `terraform.tfvars`, and `gha-plan`'s access to every env's state).
- **Tools:** Python 3.12 venv (1.1), Docker (0.1, 1.2), Terraform 1.17.2, AWS CLI 2.34.49.
- **Access:** admin profile `p0-admin`; repo secrets `AWS_PLAN_ROLE_ARN` and `ALERT_EMAIL` (Phase 2); the email inbox your alarms go to.

## 3. Time estimate

**6.5–8.5 hours** (Lab 1: 45 min · Lab 2: 45 min · Lab 3: 1 h · Lab 4: 1 h · Lab 5: 1–1.5 h · Lab 6: 1.5–2 h, including a merge and a bring-up with approval · Incident lab: 1 h · teardown 15 min).

## 4. Cost estimate

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| `dev` env (Labs 6 + incident) | yes | ≈ USD 0.055/hour (Phase 2 contract §6) | ≤ 3 h | ≤ USD 0.17 |
| Dev's monitoring (dashboard + 5 alarm metrics) and the bring-up's green task | yes, prorated | USD 3.50/month; ≈ USD 0.005 per deployment (Phase 2 contract §6) | ≤ 3 h; 1–2 deployments | ≈ USD 0.02 |
| Secrets Manager secret `orders/dev/api-key` | yes, prorated monthly | USD 0.40 per secret-month; USD 0.05 per 10,000 API calls | ≤ 1 day | ≤ USD 0.02 |
| GitHub Actions minutes | — | free for public repos / within the free allowance for private | ~30 min | USD 0 |
| Scanners (gitleaks, pip-audit, bandit, Trivy, Checkov, conftest) | — | open source, run locally/CI | — | USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free trial assumed (new secrets may get a 30-day trial, see pricing page). Secrets Manager figure is the author's as of 2026-11-17, **not yet checked** against https://aws.amazon.com/secrets-manager/pricing/. Env figure from the Phase 2 contract §6.
- **Total if you follow teardown:** under **USD 0.25**.
- **If you skip teardown: ≈ USD 1.45/day** (dev env 0.055 × 24 = 1.32 + monitoring 3.50 / 30 = 0.117 + secret 0.40 / 30 = 0.013).

## 5. Concepts

### Why "shift left"

Every security problem is cheaper to stop before it's deployed. A leaked key found in a pull request costs one rotation; found by an attacker, it costs your account. DevSecOps means the **pipeline** checks, every time, so security doesn't depend on someone remembering.

### Five checks, five different problems

| Check | Problem it catches | Tool (pinned) |
|---|---|---|
| **Secret scanning** | Keys/tokens committed to Git | gitleaks **8.30.1** |
| **Dependency audit** | Python packages with known vulnerabilities (CVEs) | pip-audit **2.10.1** |
| **Static analysis (SAST)** | Risky code patterns (e.g. `subprocess(shell=True)`, hard-coded passwords) | bandit **1.9.4** |
| **Image scanning** | Vulnerable OS packages and libraries inside the built image | Trivy **0.76.2** — pinned on purpose: compromised releases were published in the March 2026 supply-chain attack (CVE-2026-33634; [OSV lists v0.69.4](https://osv.dev/vulnerability/CVE-2026-33634); the legacy course lists 0.69.4–0.69.6) |
| **IaC scanning** | Insecure Terraform (open security groups, unencrypted storage) against hundreds of built-in rules | Checkov **3.4.5** |

### Policy-as-code

Scanners know *general* best practice. Your team also has **its own rules** — "every resource must carry an `env` tag", "nothing opens port 22 to the internet". **Policy-as-code** writes those rules in a language a tool can test, so they're reviewed like code and enforced on every plan. Here: **conftest 0.71.1** runs **Rego** policies (the Open Policy Agent language) against `terraform show -json` output.
Source: https://www.conftest.dev/ · https://www.openpolicyagent.org/docs/policy-language

### Where secrets live

An environment variable typed into a task definition is visible to anyone who can read the task definition. **AWS Secrets Manager** stores the value encrypted; ECS fetches it **at task start** using the **task execution role**, and injects it as an env var. Two consequences you'll use in the incident lab:

1. If the execution role can't read the secret, or the secret is gone, **new tasks can't start** (`ResourceInitializationError`).
2. Deleting a secret is **not instant** by default — it's *scheduled* with a 7–30 day recovery window, during which you can **restore** it.

Sources: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/secrets-envvar-secrets-manager.html · https://docs.aws.amazon.com/secretsmanager/latest/userguide/manage_delete-restore-secret.html

### Keeping the value out of Terraform state

If Terraform sets a secret's value, the value is stored in Terraform state. This module has Terraform create the secret **container** only, and you set the value with the CLI — so the state file never holds it.

---

## 6. Labs

> **Region:** `us-east-1` everywhere.
>
> **Every new terminal** (Phase 2's lines):
>
> ```bash
> cd ~/aws-devops-platform
> export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
> aws login --profile p0-admin          # if your session has expired
> eval "$(aws configure export-credentials --profile p0-admin --format env)"
> ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
> export TF_VAR_alert_email=you@example.com
> ```
>
> Work on a branch: `git switch main && git pull && git switch -c phase3/devsecops`. Install the scanner tools into their own venv:
>
> ```bash
> python3 -m venv .venv-security && source .venv-security/bin/activate   # its own venv: checkov pins its own boto3
> pip install pip-audit==2.10.1 bandit==1.9.4 checkov==3.4.5
> pip freeze > requirements-security.txt      # every package, dependencies included, pinned with == (as 1.1 did for the app)
> echo ".venv-security/" >> .gitignore
> ```
>
> Binary tools (Linux x86_64 / WSL; macOS: pick the `darwin` asset from the same release page):
>
> ```bash
> mkdir -p ~/.local/bin
> curl -fsSL https://github.com/gitleaks/gitleaks/releases/download/v8.30.1/gitleaks_8.30.1_linux_x64.tar.gz | tar xz -C ~/.local/bin gitleaks
> curl -fsSL https://github.com/open-policy-agent/conftest/releases/download/v0.71.1/conftest_0.71.1_Linux_x86_64.tar.gz | tar xz -C ~/.local/bin conftest
> gitleaks version      # expect: 8.30.1
> conftest --version    # expect: Conftest: 0.71.1 …
> ```
>
> Trivy runs from its pinned container image, so there's nothing to install: `docker run --rm aquasec/trivy:0.76.2 --version`.

### Lab 1 — Catch a leaked token before it's pushed

- **Region:** none (local Git).
- **Task:**

```bash
gitleaks git . --redact -v                       # scan full history — expect: no leaks found
git switch -c leak-test
FAKE="ghp_$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 36)"   # random, not a real token
echo "GITHUB_TOKEN=$FAKE" > leaked.env && git add -f leaked.env && git commit -qm "oops"
gitleaks git . --redact -v; echo "exit: $?"
```

- **Expected result:** the second scan reports **1 leak** (rule `github-pat`, file `leaked.env`, secret shown as `REDACTED`) and exits non-zero.
- **Verification command:** `gitleaks git . --redact --log-opts="main..leak-test"; echo $?` → non-zero, and `gitleaks git . --redact --log-opts="main"; echo $?` → `0`.
- **Teardown command:** `git switch phase3/devsecops && git branch -D leak-test` (never pushed — nothing to rotate. If you *had* pushed it: revoke first, then clean history — Phase 0 Git module).
- **Cost note:** USD 0.

### Lab 2 — Dependency audit and static analysis

- **Region:** none.
- **Task:**

```bash
pip-audit -r app/requirements.txt --strict
bandit -r app -ll
```

Then prove both gates work:

```bash
# A known-vulnerable package, audited on its own (an old requests pin conflicts with FastAPI's
# dependencies, so mixing it into app/requirements.txt gives a resolver error instead of a CVE report)
printf 'requests==2.19.1\n' > /tmp/vuln-reqs.txt
pip-audit -r /tmp/vuln-reqs.txt --no-deps; echo "pip-audit: $?"

# A risky pattern bandit rates HIGH: shell=True with a command built from a variable
printf '\nimport os, subprocess\nsubprocess.call(f"echo {os.getenv(\x27USER\x27)}", shell=True)\n' >> app/main.py
bandit -r app -ll; echo "bandit: $?"
```

(A *literal* string with `shell=True` is rated LOW and hidden by `-ll`; a command built from input is what actually gets people hacked.)

- **Expected result:** both commands pass on the clean code; `pip-audit` on `/tmp/vuln-reqs.txt` lists vulnerabilities for `requests` 2.19.1 (e.g. CVE-2018-18074) and exits non-zero; `bandit` reports **B602** (`subprocess_popen_with_shell_equals_true`, severity HIGH) and exits non-zero.
- **Verification command:** `pip-audit -r app/requirements.txt --strict; echo "pip-audit: $?"; bandit -r app -ll -q; echo "bandit: $?"` → both `0` after you revert.
- **Teardown command:** `git checkout -- app/main.py && rm -f /tmp/vuln-reqs.txt`
- **Cost note:** USD 0.

### Lab 3 — Scan the image

- **Region:** none (local Docker).
- **Task:**

```bash
docker build -t aws-devops-platform:scan .
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock aquasec/trivy:0.76.2 \
  image --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 aws-devops-platform:scan
echo "trivy exit: $?"
```

`--ignore-unfixed` skips CVEs with no fix available yet — you can't act on those, and failing on them trains people to ignore the gate.

- **Expected result:** a table per target (OS packages, Python packages). Exit `0` if no fixable HIGH/CRITICAL; exit `1` otherwise.
- **If it fails:** rebuild on the newest patch of your pinned base image (e.g. bump `python:3.12.<patch>-slim`) **and** the same patch in `ci.yml`'s `setup-python`, so CI tests the Python the image runs (Phase 2 contract §3); rebuild, rescan. Record any finding you accept in `.trivyignore` **with a comment and an expiry date**.
- **Verification command:** the command above prints `trivy exit: 0`.
- **Teardown command:** `docker image rm aws-devops-platform:scan`
- **Cost note:** USD 0.

### Lab 4 — Scan the Terraform

- **Region:** none.
- **Task:** `checkov -d infra --framework terraform --compact --quiet`
- **Expected result:** a list of `FAILED` checks (counts depend on your Phase 2 code and Checkov's rule set — don't compare with anyone else's numbers). For each failure, either **fix it** or **suppress it in code with a reason**.

  Several are Phase 2 decisions, not mistakes: suppress them with the decision as the reason. Expect findings like these (the exact check IDs vary by Checkov version):
  - an HTTP listener with no HTTPS: the optional HTTPS track (MAPPING M-5);
  - tasks with public IPs in public subnets: ADR 0001 (no NAT);
  - 14-day log retention: 2.7's choice for a lab;
  - no deletion protection on the load balancer: `teardown.sh` must be able to delete it;
  - no load-balancer access logs: the app's JSON logs (2.7) cover it.

  Two rules for fixes: after a fix, `teardown.sh dev` must still exit 0 (deletion protection would break it); and read the plan first, because some "fixes" **replace** a resource. Changing the ECR repository's encryption, for example, would delete the repository and its images. A fix under `infra/bootstrap` is applied by you, by hand, from your usual clone (ADR 0005); a fix in a module is applied by you too: CI can't change infrastructure (Phase 2 contract §2). The skip goes inside the resource:

```hcl
  #checkov:skip=CKV_AWS_2:HTTP listener is intentional in dev; HTTPS is the optional track (MAPPING M-5)
```

- **Verification command:** `checkov -d infra --framework terraform --compact --quiet; echo "checkov: $?"` → `checkov: 0`, and `grep -rnE 'checkov:skip=[A-Z0-9_]+[[:space:]]*$' infra` → no output (no skip without a reason).
- **Teardown command:** none (code changes kept).
- **Cost note:** USD 0.

### Lab 5 — Your team's rules as policy-as-code, and all gates in CI

- **Region:** `us-east-1` (plan reads the dev state).
- **Task:**

**5a. Write the policy** in `policy/terraform.rego`:

```rego
package main

import rego.v1

# Rule 1: every taggable resource being created or updated carries an env tag.
deny contains msg if {
  some rc in input.resource_changes
  some action in rc.change.actions
  action in {"create", "update"}
  tags := object.get(rc.change.after, "tags_all", null)
  tags != null
  not tags.env
  msg := sprintf("%s has no 'env' tag", [rc.address])
}

# Rule 2: nothing opens SSH (22) to the whole internet.
deny contains msg if {
  some rc in input.resource_changes
  rc.type == "aws_vpc_security_group_ingress_rule"
  rc.change.after.cidr_ipv4 == "0.0.0.0/0"
  rc.change.after.from_port <= 22
  rc.change.after.to_port >= 22
  msg := sprintf("%s opens port 22 to 0.0.0.0/0", [rc.address])
}

# ip_protocol "-1" means all protocols and all ports (from_port/to_port are null), so 22 is included.
deny contains msg if {
  some rc in input.resource_changes
  rc.type == "aws_vpc_security_group_ingress_rule"
  rc.change.after.cidr_ipv4 == "0.0.0.0/0"
  rc.change.after.ip_protocol == "-1"
  msg := sprintf("%s opens ALL ports (including 22) to 0.0.0.0/0", [rc.address])
}

deny contains msg if {
  some rc in input.resource_changes
  rc.type == "aws_security_group"
  some rule in object.get(rc.change.after, "ingress", [])
  "0.0.0.0/0" in rule.cidr_blocks
  rule.from_port <= 22
  rule.to_port >= 22
  msg := sprintf("%s opens port 22 to 0.0.0.0/0", [rc.address])
}
```

**5b. Test it against a real plan.** The policies check names, tags and ports, not which image runs, so any tag will do: when dev is down, the plan simply shows a full build.

```bash
terraform -chdir=infra/envs/dev init -input=false -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
terraform -chdir=infra/envs/dev plan -input=false -lock-timeout=10m -var "image_tag=sha-000000000000" -out=tfplan.bin
terraform -chdir=infra/envs/dev show -json tfplan.bin > plan.json
conftest test plan.json --policy policy/
```

Then break it on purpose: add an SG ingress rule for port 22 from `0.0.0.0/0` to the ecs-service module, re-plan, re-test.

**5c. Gate the pipeline.** Add `.github/workflows/security.yml`:

```yaml
name: security
on:
  pull_request:
permissions:
  contents: read
  id-token: write
jobs:
  secrets:
    runs-on: ubuntu-24.04
    timeout-minutes: 10
    env:
      BASE_REF: ${{ github.base_ref }} # passed through env, not pasted into the script (as in Phase 2)
    steps:
      - uses: actions/checkout@v7
        with: { fetch-depth: 0 }
      - run: |
          curl -fsSL https://github.com/gitleaks/gitleaks/releases/download/v8.30.1/gitleaks_8.30.1_linux_x64.tar.gz | tar xz gitleaks
          ./gitleaks git . --redact -v --log-opts="origin/${BASE_REF}..HEAD"
  python:
    runs-on: ubuntu-24.04
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@v7
      - uses: actions/setup-python@v7
        with: { python-version: "3.12.16" }
      - run: pip install -r requirements-security.txt
      - run: pip-audit -r app/requirements.txt --strict
      - run: bandit -r app -ll
      - run: checkov -d infra --framework terraform --compact --quiet
  image:
    runs-on: ubuntu-24.04
    timeout-minutes: 20
    steps:
      - uses: actions/checkout@v7
      - run: docker build -t app:ci .
      - run: >
          docker run --rm -v /var/run/docker.sock:/var/run/docker.sock aquasec/trivy:0.76.2
          image --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 app:ci
  policy:
    runs-on: ubuntu-24.04
    timeout-minutes: 20
    env:
      TF_VAR_alert_email: ${{ secrets.ALERT_EMAIL }} # monitoring (2.8) needs it on every plan
    steps:
      - uses: actions/checkout@v7
      - uses: aws-actions/configure-aws-credentials@v6
        with:
          role-to-assume: ${{ secrets.AWS_PLAN_ROLE_ARN }} # read-only gha-plan: a pull request may never use gha-deploy (2.4)
          aws-region: us-east-1
      - uses: hashicorp/setup-terraform@v4
        with: { terraform_version: 1.17.2, terraform_wrapper: false }
      - run: |
          curl -fsSL https://github.com/open-policy-agent/conftest/releases/download/v0.71.1/conftest_0.71.1_Linux_x86_64.tar.gz | tar xz conftest
          ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
          terraform -chdir=infra/envs/dev init -input=false -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
          terraform -chdir=infra/envs/dev plan -input=false -lock-timeout=10m -var "image_tag=sha-000000000000" -out=tfplan.bin
          terraform -chdir=infra/envs/dev show -json tfplan.bin > plan.json
          ./conftest test plan.json --policy policy/
```

(`terraform_wrapper: false` stops the setup action's wrapper from adding text to `show -json` output. The policy job uses **`gha-plan`**: pull requests run unreviewed code, and `gha-deploy` trusts only `main`, so it would fail here anyway. Since 3.1, `gha-plan` may read each env's state and take its lock, and change nothing.)

Commit `policy/`, `security.yml`, `requirements-security.txt` and the Checkov skips, push `phase3/devsecops`, and open a pull request (don't merge yet: Lab 6 adds to it).

- **Expected result:** clean code → `conftest` prints `N tests, N passed, 0 failures`; with the port-22 rule → `FAIL - … opens port 22 to 0.0.0.0/0` and non-zero exit. On the PR, the four `security` jobs are green.
- **Verification command:** `conftest test plan.json --policy policy/; echo "conftest: $?"` → `0` on clean code, `1` with the bad rule. In the PR's **Checks** tab (UI as of 2026-12-16), `security / secrets`, `python`, `image`, `policy` all pass.
- **Teardown command:** `rm -f plan.json infra/envs/dev/tfplan.bin` and remove the port-22 rule. Add `plan.json` and `*.bin` to `.gitignore`.
- **Cost note:** USD 0 (plan only).

### Lab 6 — Move the API key into Secrets Manager

- **Region:** `us-east-1`
- **Task:** make the app able to check an API key, merge that, then give dev a key that lives only in Secrets Manager and bring dev up with it.

**6a. The app checks a key** (it doesn't yet: Phase 2 had nothing to protect, Phase 2 contract §3). Until now anyone who can reach the load balancer can create orders. The rule: if the environment variable `ORDERS_API_KEY` is set, `POST /orders` needs a header `x-api-key` with exactly that value, or it answers `401`. If it isn't set, nothing changes, so every earlier module and test still works.

This goes to `main` on its own small branch, because an image has to be published before dev can run it:

```bash
git switch main && git pull && git switch -c feature/api-key
R=~/aws-devops-course/phases/phase-3/02-devsecops/solutions/aws-devops-platform
cp "$R/app/main.py" app/main.py && cp "$R/tests/test_api_key.py" tests/
git diff app/main.py               # read it: _require_api_key, hmac.compare_digest, the Header parameter
deactivate 2>/dev/null; source .venv/bin/activate        # the app's venv (1.1), not .venv-security: it has pytest
python -m pytest -q                # expect: all pass, 4 of them new
git add app tests && git commit -m "POST /orders requires x-api-key when ORDERS_API_KEY is set" && git push -u origin feature/api-key
```

`hmac.compare_digest` compares in the same time however many characters match, so an attacker can't guess the key one character at a time by timing answers. FastAPI fills the `x_api_key` parameter from the `x-api-key` header.

Open the pull request, merge it when CI is green, and delete the branch (UI as of 2026-12-16). Dev must be **down** (`./scripts/env_is_up.sh dev` → `up=false`), so the Deploy run only publishes the image. Then bring the change into your working branch:

```bash
git switch main && git pull
IMAGE_TAG="sha-$(git rev-parse HEAD | cut -c1-12)"; echo "$IMAGE_TAG"     # the image with the key check
git switch phase3/devsecops && git merge --no-edit main
```

**6b. Terraform creates the secret (no value).** Create `infra/envs/dev/secrets.tf`, named after the env so the same file works in every env:

```hcl
variable "enable_api_key_secret" {
  type    = bool
  default = false # off unless a module needs it, so later modules don't create an empty secret
}

resource "aws_secretsmanager_secret" "api_key" {
  count = var.enable_api_key_secret ? 1 : 0
  name  = "orders/${var.env}/api-key"
  # Course only: destroy deletes immediately, so teardown leaves nothing billing.
  # In production keep 7–30 days so a mistaken delete can be undone (the incident lab shows why).
  recovery_window_in_days = 0
}
```

In `infra/envs/dev/main.tf`, inside `module "ecs_service"`, add:

```hcl
  # 3.2: the API key, from Secrets Manager, only when the secret is turned on.
  container_secrets = var.enable_api_key_secret ? { ORDERS_API_KEY = aws_secretsmanager_secret.api_key[0].arn } : {}
```

The Phase 2 module grants the task execution role `secretsmanager:GetSecretValue` on exactly the ARNs in this map (Phase 2 contract §4). Copy `secrets.tf` and the `main.tf` change to `infra/envs/staging/` and `infra/envs/prod/` too, so the three envs keep identical code (3.1 Lab 2); the secret stays off there. Then turn it on for dev only:

```bash
cp infra/envs/dev/secrets.tf infra/envs/staging/ && cp infra/envs/dev/secrets.tf infra/envs/prod/
cp infra/envs/dev/main.tf infra/envs/staging/main.tf && cp infra/envs/dev/main.tf infra/envs/prod/main.tf
echo 'enable_api_key_secret = true' >> infra/envs/dev/terraform.tfvars
terraform -chdir=infra/envs/dev init -input=false -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG" -target='aws_secretsmanager_secret.api_key[0]'
```

`-target` creates just the secret, so it can hold a value before any task tries to read it.

**CI must be able to read the secret's settings too.** Once this is merged and dev is up, every plan of dev (the `policy` job, 3.1's plan matrix, the drift check) refreshes `aws_secretsmanager_secret`, and `gha-plan` and `gha-deploy` can't describe secrets yet. Add two read-only actions to the shared `terraform_read_actions` list in `infra/bootstrap/deploy-permissions.tf`:

```hcl
    "secretsmanager:DescribeSecret",    # 3.2: refresh the API key secret's settings (never its value)
    "secretsmanager:GetResourcePolicy",
```

and apply bootstrap yourself, as always (ADR 0005): `terraform -chdir=infra/bootstrap plan` (expect: `deploy-dev` and `plan-dev` change in place), then `apply`. Neither action can read the secret's **value**: that needs `GetSecretValue`, which only the task execution role has.

**6c. Set the value from the CLI** so it never touches Terraform state, then bring dev up the Phase 2 way (Phase 2 contract §5):

```bash
aws secretsmanager put-secret-value --secret-id orders/dev/api-key \
  --secret-string "$(aws secretsmanager get-random-password --password-length 32 --exclude-punctuation --query RandomPassword --output text)"
terraform -chdir=infra/envs/dev apply -var "image_tag=$IMAGE_TAG"
./scripts/approve.sh dev continue          # repeat after a minute if it "isn't waiting for approval (yet?)"
./scripts/verify_deploy.sh dev "$IMAGE_TAG"
```

Confirm the new alert subscription email (dev's topic was recreated).

- **Expected result:** `apply` builds dev with a task definition that has a `secrets` entry; after approval, `POST /orders` without the header returns `401`; with the header, `201`.
- **Verification command:**

```bash
ALB="http://$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
KEY="$(aws secretsmanager get-secret-value --secret-id orders/dev/api-key --query SecretString --output text)"
curl -s -o /dev/null -w '%{http_code}\n' -X POST "$ALB/orders" -H 'content-type: application/json' -d '{"item":"x"}'
# expect: 401
curl -s -o /dev/null -w '%{http_code}\n' -X POST "$ALB/orders" -H 'content-type: application/json' -H "x-api-key: $KEY" -d '{"item":"x"}'
# expect: 201
aws ecs describe-task-definition --task-definition orders-dev \
  --query 'taskDefinition.containerDefinitions[0].secrets' --output table
# expect: ORDERS_API_KEY → the secret ARN (not the value)
terraform -chdir=infra/envs/dev state pull | grep -c "$KEY"
# expect: 0   (the value is not in state)
unset KEY
```

- **Teardown command:** at module end (section 9).
- **Cost note:** ≈ USD 0.013/day for the secret, plus dev and its monitoring while up (≈ USD 0.06/hour).

## 7. Debugging lab (incident)

- **Scenario — the page you get:**

> 🚨 **Email from AWS Notifications — 03:12 — `ALARM: "orders-dev-no-healthy-targets"`** (2.8). `curl …/health` → **503**. Last deploy: none in 14 hours. A teammate posted in #ops at 02:50: *"cleaning up unused secrets in the account 🧹"*. **You're on call. Restore service, find the root cause, and propose one prevention.**

- **How to create the broken state** (dev from Lab 6 must be up, its deployment finished):

```bash
export COURSE=<path to your clone of this course repo>
bash "$COURSE/phases/phase-3/02-devsecops/labs/incident-secret-outage/break.sh"
```

Wait ~2 minutes, then check the symptom.

- **Symptom you will see:** `curl http://<alb>/health` → `503 Service Temporarily Unavailable`. The ECS service shows `runningCount: 0` and keeps trying to start tasks. Within a few minutes, your alarm email: `ALARM: "orders-dev-no-healthy-targets"` (2.8). Follow the runbook's alarm section.
- **Your task:** using `aws ecs describe-services` (events), `aws ecs list-tasks --desired-status STOPPED` + `describe-tasks` (`stoppedReason`), and `aws secretsmanager describe-secret`, find the cause, **restore service without changing Terraform code**, and write a 3-line incident note (impact, root cause, prevention).
- **Done when:**

```bash
curl -fsS "http://$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)/health"   # {"status":"ok"}
aws ecs describe-services --cluster orders-dev --services orders-api \
  --query 'services[0].[runningCount,desiredCount]' --output text                       # 1	1
aws secretsmanager describe-secret --secret-id orders/dev/api-key --query DeletedDate --output text   # None
```

- **Teardown:** nothing extra — section 9 removes the env and secret. (Restarting tasks isn't a new deployment, so there's nothing to approve.)

Diagnosis path: `solutions/incident.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. Name the five scanners in `security.yml` and the one problem each catches that the others can't.
2. Why does Lab 3 use `--ignore-unfixed`, and what's the risk of using it?
3. Show a `checkov:skip` from your repo and explain why the reason text matters.
4. Write (or point to) the Rego rule that would fail a plan creating an untagged resource. Run `conftest` to prove it fires.
5. Prove the API key value is not in Terraform state, and explain why Lab 6 set it with the CLI.
6. Which IAM role reads the secret at task start — the task role or the task execution role? What error do you get if it can't?
7. A secret was deleted 2 days ago with the default recovery window. Can you get it back? With which command? What if it was deleted with `--force-delete-without-recovery`?
8. Why is Trivy pinned to an exact version in this course, more than any other tool?

## 9. Teardown

```bash
export AWS_REGION=us-east-1
# 1. Destroy the env. Terraform removes the service before the secret it references,
#    and recovery_window_in_days = 0 deletes the secret immediately.
./scripts/teardown.sh dev; echo "exit: $?"     # expect: … nothing tagged env=dev left …, exit: 0
# 2. Turn the secret off for later modules, so the next dev apply doesn't recreate it
sed -i 's/^enable_api_key_secret *= *true/enable_api_key_secret = false/' infra/envs/dev/terraform.tfvars
docker image rm aws-devops-platform:scan 2>/dev/null || true
```

**Confirm nothing is left:**

```bash
aws secretsmanager list-secrets --include-planned-deletion \
  --query "SecretList[?starts_with(Name, 'orders/')].[Name,DeletedDate]" --output text
# expect: no output. Deletion runs in the background — if the secret still shows, wait a minute and re-run.
# If it shows a DeletedDate (scheduled, e.g. left over from the incident lab): restore it, then delete it immediately:
#   aws secretsmanager restore-secret --secret-id orders/dev/api-key
#   aws secretsmanager delete-secret --secret-id orders/dev/api-key --force-delete-without-recovery
python3 scripts/check_tags.py dev; echo "exit: $?"
# expect: … nothing tagged env=dev left …, exit: 0
./scripts/env_is_up.sh dev
# expect: up=false
```

Merge `phase3/devsecops` (merge commit, delete the branch; UI as of 2026-12-16) with `enable_api_key_secret = false`, while dev is down: the security workflow, `policy/`, `requirements-security.txt` and the three `secrets.tf` files stay in the repo; the secret is only created when a module turns it on. The app keeps its key check, which is off while `ORDERS_API_KEY` is unset.

## 10. Last verified

- **Date:** NOT YET VERIFIED — drafted 2026-11-17; updated 2026-12-16 against the finished Phase 2 (session 23). The exact Secrets Manager actions the provider calls when refreshing a secret are unverified against the provider source; `DescribeSecret` and `GetResourcePolicy` are the ones the qa review expects.
- **Verified by:** —
- **Region:** `us-east-1`
- **Versions:** gitleaks 8.30.1 · pip-audit 2.10.1 · bandit 1.9.4 · Trivy 0.76.2 (`aquasec/trivy:0.76.2`) · Checkov 3.4.5 · conftest 0.71.1 · Terraform 1.17.2 · `hashicorp/aws` 6.75.0 · AWS CLI 2.34.49 · Python 3.12.16 · runner `ubuntu-24.04` · `actions/checkout@v7` · `actions/setup-python@v7` · `aws-actions/configure-aws-credentials@v6` · `hashicorp/setup-terraform@v4`
- **Notes:** versions read from PyPI and GitHub release APIs on 2026-11-17. **Scanner CLI flags were not run** (downloading binaries was not permitted in the authoring session) — they follow each tool's documented interface and were reviewed by the qa agent on 2026-11-17 (gitleaks version output, bandit B602 severity, requests 2.19.1 CVEs confirmed from source/advisory data). Written against `phases/phase-2/CONTRACT.md`; updated to the reconciled contract on 2026-12-16 (C1–C3, C9). The API-key app change and its 4 tests ran with pytest against the Phase 2 reference app and its pinned dependencies: 23 passed.
