# Phase 2 exit evidence

<!-- Copy to docs/phase-2-evidence.md in your aws-devops-platform repo and fill it in.
     The rules: assessments/phase-2-gate.md in the course.
     Paste real commands and real output, with your 12-digit account ID replaced by <account-id>:
       ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
       <command> | sed "s/$ACCOUNT_ID/<account-id>/g"  -->

- **Name:**
- **Date the gate was completed:**

## Gate A: Path complete

| Module | Self-check passed on |
|---|---|
| 2.1 ECS on Fargate by hand | |
| 2.2 Terraform for real | |
| 2.3 Continuous deployment | |
| 2.4 Terraform in CI + drift | |
| 2.5 Safe releases I: versioned, immutable artifacts | |
| 2.6 Safe releases II: blue/green, approval, rollback | |
| 2.7 Observability I: logs, metrics, SLOs | |
| 2.8 Observability II: alarms, dashboards, incident drill | |

## Gate B: Debugging labs 2.1–2.8

### 2.1 "The service is running, but the load balancer says no"

```text
```

Why it broke:

### 2.2 "Error acquiring the state lock"

```text
```

Why it broke:

### 2.3 "The deploy job can't register the task definition" (screenshot of the green re-run: `docs/…`)

```text
```

Why it broke:

### 2.4 "The plan job can't get AWS credentials" (screenshot of the green re-run: `docs/…`)

```text
```

Why it broke:

### 2.5 "The deploy check says OK, but /version disagrees"

```text
```

Why it broke:

### 2.6 "A bad release went live, and nothing rolled it back"

```text
```

Why it broke:

### 2.7 "The SLO report says nobody is using the API"

```text
```

Why it broke:

### 2.8 "The alarm that cries wolf"

```text
```

Why it broke:

### 2.9 "Teardown says clean, the bill says otherwise" (this module's; not required by the gate, but keep it)

```text
```

What was left, why the tools missed it, which output found it:

## Gate C: Rebuilt, torn down, costed

- **Clean-room rebuild date:**
- **Started (fresh clone):** HH:MM UTC · **R2 first passed:** HH:MM UTC
- **Commit on main that was rebuilt:**

### Rebuild log

<!-- Paste ~/clean-room/rebuild-log.md. "None" is allowed, but be honest. -->

| Time | What the README was missing or got wrong | What I did |
|---|---|---|

### R1–R6 (dev up)

```text
```

### T1–T6 (same day, after teardown)

```text
```

### K1–K4 (second sitting, at least 24 hours after Lab 1)

- **Run on:**

```text
```

- **Cost report:** `docs/cost.md`

## Gate D: Written explanations, decisions and summary

### E1: A release, end to end (200–300 words)

### E2: Terraform with more than one pair of hands (150–250 words)

### E3: Knowing users are hurting (150–250 words)

### Decision records

- ADR 0001 (`adr/0001-public-subnets-no-nat.md`)
- ADR 0002 (`adr/0002-single-dev-environment.md`)
- ADR 0003 (`adr/0003-ecs-native-blue-green.md`)
- ADR 0004 (`adr/0004-oidc-not-access-keys.md`)
- ADR 0005 (`adr/0005-remote-state-s3-lockfile.md`)

### Summary and README

- Phase 2 summary (`phase-2-summary.md`)
- `README.md`, section **Rebuild from scratch** (every rebuild-log row is now covered)

## Result

| A | B | C | D |
|---|---|---|---|
| | | | |

### Self-grading (Gate D)

| Item | Score / pass | The sentence that earns it |
|---|---|---|
| E1 | /2 | |
| E2 | /2 | |
| E3 | /2 | |
| ADR 0001–0005 | ✅/❌ each | |
| Summary | ✅/❌ | |
| README | ✅/❌ | |
