# Phase 1 exit evidence

<!-- Copy to docs/phase-1-evidence.md in your aws-devops-platform repo and fill it in.
     The rules: assessments/phase-1-gate.md in the course.
     Paste real commands and real output, with your 12-digit account ID replaced by <account-id>:
       ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
       <command> | sed "s/$ACCOUNT_ID/<account-id>/g"  -->

- **Name:**
- **Date the gate was completed:**

## Gate A: Path complete

| Module | Self-check passed on |
|---|---|
| 1.1 The app: build and test locally | |
| 1.2 Containers: Dockerfile and Compose | |
| 1.3 Continuous integration with GitHub Actions | |
| 1.4 Infrastructure as Code intro | |
| 1.5 CI publishes images to ECR via OIDC | |

## Gate B: Debugging labs 1.1–1.5

### 1.1 "It works on my machine"

```text
```

Why it broke:

### 1.2 "The app works, but Compose says unhealthy"

```text
```

Why it broke:

### 1.3 "CI is happy" (screenshot of the green check: `docs/…`)

Why it broke (two causes):

### 1.4 "Terraform wants to create something that already exists"

```text
```

Why it broke:

### 1.5 "Not authorized to perform sts:AssumeRoleWithWebIdentity" (screenshot of the green re-run: `docs/…`)

```text
```

Why it broke:

## Gate C: Pipeline proven, account clean

- **Date and time the checks were run:**
- **Commit on main:**

```text
# P1
# P2
# P3
# P4
# P5
# P6
```

- **P7 screenshot:** `docs/phase-1-pipeline.png`

## Gate D: Written explanations

### E1: OIDC instead of keys (150–250 words)

### E2: Terraform state (150–250 words)

### E3: Your pipeline, end to end (150–250 words)

### README

The updated `README.md` covers: what it is · run and test locally · what CI does · how images are published and tagged · which version is running · cost to keep · teardown · what's not built yet.

## Result

| A | B | C | D |
|---|---|---|---|
| | | | |
