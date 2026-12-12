# Self-check answers · 1.4 Infrastructure as Code intro: Terraform with local state

> Not linked from the module.

**1. Terraform vs `build.sh`.** In 0.6 you wrote, for each resource, the lookup by tags, the create, the handling of half-finished runs, and a separate teardown script in reverse order, and nothing showed you what would change before it changed. Terraform does all of that from a *description* of the end result: it remembers what it created (state), compares, works out the order from references, shows a plan before acting, and can destroy in the right order with one command.

**2. Plan symbols.** `+` create; `~` update in place (same object, changed setting); `-` destroy; `-/+` destroy and create a new one ("must be replaced"). `-/+` and `-` deserve a second read: replacing means the old object, and everything in it (for ECR, every image), is deleted, even though the change that caused it can look like a harmless edit. Look for `# forces replacement` to see which setting did it.

**3. `terraform.tfstate`.** It maps each resource in your files to the real object (its ID) and records the last known settings, so Terraform knows what it manages and what has changed. Not in Git because: it can hold secrets in plain text for some resource types; and with several copies (one per clone) they diverge and Terraform acts on out-of-date information, which shared, locked state storage solves.

**4. `.terraform.lock.hcl`.** The exact provider version chosen within your constraint (`hashicorp/aws` 6.75.0) and checksums of its packages for each platform. It goes in Git so every clone and every machine installs the *same* provider and can verify it wasn't tampered with: the Terraform equivalent of 1.1's pinned requirements.

**5. Rename → replace.** An ECR repository's name can't be changed after creation (the AWS API has no rename). So the only way to make reality match a new name is to destroy the old repository and create a new one, and the provider marks `name` as "forces replacement". The same applies to the lifecycle policy, which is attached to that repository.

**6. Console change.** `plan` reads the real settings from AWS first, so it shows the difference as a change back to what the files say (for example `~ scan_on_push = false -> true`). The next `apply`, by anyone, reverts the colleague's change. Wanted changes belong in the files, through a pull request.

**7. Lost state.** Terraform only knows about objects recorded in state, and it doesn't go looking for existing objects with matching names: that would risk silently taking over something it shouldn't. So it planned a create, and AWS refused because the name was taken. Fix: `import` blocks for both resources with the repository name as ID; the plan showed `2 to import, 0 to add`, and after `apply` the next plan showed no changes.

**8. `-detailed-exitcode`.** `0`: no changes; `2`: changes are pending; `1`: error. It lets a script (or a CI job) tell "everything matches" apart from "something differs" without reading the text, for example to detect drift.
