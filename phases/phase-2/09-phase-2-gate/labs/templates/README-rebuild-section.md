
## Rebuild from scratch

<!-- Module 2.9, Lab 2. Replace every TODO with the exact commands YOU type. Write for a stranger:
     tools installed, access to the AWS account and this repo, never seen your terminal.
     Lab 3 tests this section in a clean shell and a fresh clone. Delete these comments when done. -->

This brings the `dev` environment up from an empty folder, and takes it down again. Dev costs about USD TODO per day while it's up (see `docs/cost.md`): tear it down at the end of every sitting.

### 1. What must already exist

<!-- Long-lived, NOT rebuilt here: bootstrap (state bucket, ECR repository, OIDC provider, gha-deploy, gha-plan),
     and where its state lives. The three repository secrets, by name. How to check each one exists. -->

TODO

### 2. Tools and versions

<!-- Every tool, with the exact version, and the command that prints it. -->

TODO

### 3. In every new terminal

<!-- Profile, region, login, credentials for Terraform, account ID, the alert email. -->

```bash
TODO
```

### 4. Which image to deploy

<!-- How to find the tag of main's latest image, and how to check it exists in ECR. -->

```bash
TODO
```

### 5. Bring dev up

<!-- init (with the backend bucket), apply. What the plan should say. -->

```bash
TODO
```

### 6. Approve the first deployment, and confirm the alert email

<!-- Blue/green pauses for a person: the command, when to run it, what "isn't waiting" means.
     The subscription confirmation email: what to click. -->

TODO

### 7. Check it works

<!-- The commands, and what each should print. -->

```bash
TODO
```

### 8. Tear it down

<!-- The one command, what success looks like, what NOT to do while it runs. -->

```bash
TODO
```
