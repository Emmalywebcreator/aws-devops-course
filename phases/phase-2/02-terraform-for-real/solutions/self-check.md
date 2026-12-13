# Self-check answers · 2.2 Terraform for real: remote state, modules, network + ECS

> Not linked from the module.

**1. Local state problems.** (a) **Copies disagree:** each person (or pipeline) has their own file, so they act on different views of reality. The S3 backend keeps **one** shared state. (b) **Two runs at once** can both write the state and corrupt it. `use_lockfile = true` writes a lock object, so the second run stops. (c) **A lost or bad file** is gone for good. A **versioned** bucket keeps every previous version to roll back to. (Also: CI can't see a file on your laptop.)

**2. Bootstrap keeps local state.** The state bucket is created *by* `bootstrap`, so `bootstrap` can't store its state in a bucket that doesn't exist yet: chicken and egg. `bootstrap` changes rarely and holds few resources, so a local state file (backed up with the repo's notes, never committed) is acceptable; everything after it uses the bucket.

**3. `.tflock`.** A small object Terraform writes next to the state (`envs/dev/terraform.tfstate.tflock`) when a `plan` or `apply` starts, using an S3 write that only succeeds if the object doesn't already exist, and deletes when it finishes. While it exists, a second run fails immediately with "Error acquiring the state lock" (or waits up to `-lock-timeout`), showing who holds it.

**4. Bucket name not in `versions.tf`.** It contains the account ID, and the course never hard-codes those (each learner's differs). It's passed once with `terraform init -backend-config="bucket=…"`, and Terraform stores the backend settings in `.terraform/terraform.tfstate` in that folder (not committed), so later commands don't need it again.

**5. `vpc_id = module.network.vpc_id`.** It passes the network module's **output** into the service module's **input**. Because one depends on the other's value, Terraform knows to create the network first (and destroy it last): references define the order, without writing it out.

**6. Replace vs update.** A task definition revision can't be changed after it's registered, so a change to `container_definitions` "forces replacement": a new revision. The service *can* be pointed at a new revision, so it's updated in place. ECS then does a rolling update: it starts a task from the new revision, waits until the load balancer reports it healthy, and only then stops the old one, so there's always a healthy task serving.

**7. "Destroy complete!" isn't proof.** It only covers what Terraform managed; anything created outside it, or left by a failed earlier run, isn't in the count. `teardown.sh` follows the destroy with `check_tags.py`, which asks AWS for anything still tagged `env=dev` and exits 1 if there is (ignoring inactive ECS leftovers that cost nothing), so "torn down" has an exit code you can check.

**8. `force-unlock`.** Safe only when you're sure nobody is running Terraform against that state (ask the person named in the lock, check CI, check your own machines). If someone is still applying, both runs write the state; one overwrites the other, and the state stops matching reality (forgotten or duplicated resources), which is much harder to repair than waiting.
