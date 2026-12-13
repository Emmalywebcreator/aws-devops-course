# Solution · 2.2 debugging lab: "Error acquiring the state lock"

> Not linked from the module. Try it first.

## The cause

Sam's `terraform apply` started, wrote the lock object `envs/dev/terraform.tfstate.tflock` next to the state in S3 (that's how `use_lockfile = true` works), and was killed before it could delete it. The lock is doing its job: as far as Terraform can tell, someone is still applying, so every new `plan` or `apply` stops rather than risk two runs writing the same state.

## Diagnosis path

**1. Read the error.** It contains everything Terraform knows about the lock:

```text
Error: Error acquiring the state lock
…
Lock Info:
  ID:        3b60845a-ce92-48d3-907f-812b01af1ff3
  Path:      tfstate-<account-id>-us-east-1/envs/dev/terraform.tfstate
  Operation: OperationTypeApply
  Who:       sam@sams-laptop
  Version:   1.17.2
  Created:   2026-12-13 17:02:11.000000000 +0000 UTC
```

Who (`sam@sams-laptop`), doing what (`apply`), since when (`Created`).

**2. Where the lock lives:**

```bash
aws s3 ls "s3://tfstate-${ACCOUNT_ID}-us-east-1/envs/dev/"
# … terraform.tfstate
# … terraform.tfstate.tflock      ← the lock
```

**3. Is anyone really running?** This is the step that matters. With a team: ask Sam (or check your CI runs: is a job applying dev right now?). On your own: is any `terraform` process running on your machines (`pgrep -a terraform`)? Here, Sam's laptop is closed and Sam is on holiday, and the lock is an hour old: nobody is applying.

## The fix

Release it the Terraform way, with the ID from the message:

```bash
terraform -chdir=infra/envs/dev force-unlock <ID from the message>
# Do you really want to force-unlock? … Enter a value: yes
# Terraform state has been successfully unlocked!
```

Then check that the state is what you expect, because Sam's apply may have changed some resources before it died:

```bash
terraform -chdir=infra/envs/dev plan -var "image_tag=$IMAGE_TAG"
```

If the plan shows changes you didn't make, that's the half-finished apply: read them, and apply again to finish the job (or let Sam decide when they're back).

**Why not delete the S3 object by hand?** It would work, but `force-unlock` only removes the lock if its ID matches the one you give it, so you can't remove a *different*, newer lock by mistake (say, a teammate who started an apply a second ago). And it's the documented way, so the next person knows what happened.

**When it's not safe:** if someone *is* applying, force-unlocking lets your run and theirs write the state at the same time. One of them wins, and the state no longer matches what exists: resources Terraform forgets about, or tries to create twice. That's much harder to fix (imports, 1.4) than waiting.

Source: https://developer.hashicorp.com/terraform/cli/commands/force-unlock

## Model explanation

An interrupted `apply` had left its lock object (`terraform.tfstate.tflock`) in the state bucket, so every new run stopped with "Error acquiring the state lock" (the message showed `sam@sams-laptop`, `OperationTypeApply`, an hour old); after confirming nobody was running Terraform, `terraform force-unlock <ID>` removed it and `plan` ran again.
