# Self-check answers · 2.4 Terraform in CI + drift detection

> Not linked from the module.

**1. `fmt` and `validate`.** `fmt -check` fails if any file isn't in Terraform's standard layout (spacing, alignment, indentation), so diffs stay about meaning. `validate` checks that the configuration makes sense: valid syntax, known arguments, correct types, references to things that exist, module inputs that match. Neither reads state or calls AWS: `init -backend=false` downloads the provider (for its schema) without touching the backend, and validation only uses that schema. So they're fast, free, and safe to run on any branch.

**2. `gha-plan`, not `gha-deploy`.** A pull request's workflow runs the branch's own version of the workflow file, before review. With `gha-deploy`, any branch could push images and roll out a task definition (and with it, any code) to dev, or change the workflow to do whatever `deploy-dev` allows. `gha-plan` can only read and take the lock, so the worst a branch can do is look.

**3. The lock.** Taking the lock means creating `terraform.tfstate.tflock` (and deleting it after): a write, but only to that one object. Without it, `plan` would either fail (it locks by default) or need `-lock=false` and risk reading the state while an apply is halfway through writing it. The state file itself stays read-only.

**4. Exit codes.** With no changes, the plan prints `No changes. Your infrastructure matches the configuration.` followed by a line saying Terraform found no differences, so no changes are needed, and `echo $?` prints `0`. `2` means "the plan has changes". In a pull request that's expected (that's what the PR is for), so the job stays green and the reviewer reads the changes. In the drift job, the code on `main` should match AWS, so `2` is drift and the job goes red. `1` is an error in both.

**5. The live image tag.** The `image_tag` variable changes the task definition. Planning with the branch's commit would show a new revision and a service update in *every* plan, hiding the real change in noise (and that image doesn't exist yet: `publish` only runs on `main`). Planning with the live tag shows only what the code changes.

**6. Merged before applying.** The Deploy run's `apply` includes the infrastructure change, and `gha-deploy` isn't allowed to make it: `AccessDenied`, red, and the new image isn't rolled out either. Recover: from `main`, a person runs `terraform -chdir=infra/envs/dev apply -var image_tag=<live tag>` (reviewing the plan), then **Re-run failed jobs** on the Deploy run, which now has only the image to roll out.

**7. A hand-changed health check interval.** The code doesn't set `interval`, so Terraform expects the provider's default, 30. Revert: if 30 seconds is right, `terraform apply` sets it back (the plan shows `~ interval = 10 -> 30`). Adopt: if 10 seconds is better (say it was changed to spot failures faster during an incident), add `interval = 10` to the target group's `health_check` block through a pull request; its plan then shows **No changes**, since AWS already has it, and you merge. Choose by asking whether the change was intended and should stay; either way, code and AWS agree afterwards. Never leave drift "for later": the next unrelated apply would silently undo it.

**8. `-lock-timeout=10m`.** Three pipelines now share dev's state: PR plans, the drift check and deploys. Without a timeout, a run that finds the lock taken fails immediately ("Error acquiring the state lock"), as in 2.2's debugging lab, e.g. a deploy failing because a drift check held the lock for a minute. With it, the run waits up to 10 minutes for the other to finish. (A stale lock still needs `force-unlock` after 10 minutes, as in 2.2.)
