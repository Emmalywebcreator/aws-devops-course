# Self-check answers · 2.5 Safe releases I: versioned, immutable artifacts

> Not linked from the module.

**1. Tag vs digest.** A tag (`sha-3f2a…`, `v1.0.0`) is a name that points at an image. A digest (`sha256:…`) is computed from the image's contents, so it *is* the image: it can't change without the contents changing. In a mutable repository a tag can be moved to another image at any time by anyone who can push; in an immutable one, once pushed, a tag never moves (it can only be deleted). A digest never changes.

**2. Copy the manifest, don't rebuild.** The manifest lists the image's layers by digest, so copying it under a new tag gives the **same digest**: the bytes that passed CI and ran in dev. A rebuild can pull an updated base image (the tag `python:3.12.16-slim` can be republished with security fixes), resolve dependencies differently, run on a different builder, and embed different timestamps: a different image you never tested. Build once, promote the same artifact.

**3. A re-run of `publish`.** It computes the same tag `sha-<commit>`. **Already published?** calls `describe-images` for it: it exists, so it writes "already in ECR … not rebuilding" and the build-and-push step is skipped. **Record the image digest** writes the same digest as the first run. Safe because the tag is immutable: if it exists, it's guaranteed to be the image this commit produced the first time. (Any error other than "not found" fails the step instead of guessing.)

**4. Lifecycle and releases.** The old rule kept the 10 newest images of any kind. Releases are by definition older than the builds after them, so after 10 more merges `v1.0.0`'s image would be expired, and a rollback to it would fail with the image not found. The new rules keep releases (30 newest) separately from builds (the 10 newest `sha-…` images). A released image still counts toward the 10, but an image matched by the release rule can't be expired by the build rule, so only unreleased builds beyond the newest 10 go.

**5. Roll back to `v1.2.0`.** `terraform -chdir=infra/envs/dev apply -var image_tag=v1.2.0`. Prove it: the running task's digest (`aws ecs describe-tasks … --query 'tasks[0].containers[0].imageDigest'`) equals ECR's digest for `v1.2.0` (`aws ecr describe-images --image-ids imageTag=v1.2.0 --query 'imageDetails[0].imageDigest'`). `/version` also shows the commit `v1.2.0` was cut from (`git rev-parse v1.2.0`).

**6. `verify_deploy.sh`.** It compares the **tag** in the service's running task definition with the expected tag. That only proves the right *name* is deployed. It's trustworthy when tags can't move (immutable repository, and nobody can change that setting outside Terraform unnoticed: 2.4's habit of checking `plan`). A stronger check would also compare the running task's `imageDigest` with the digest recorded at publish time.

**7. Strategies.** Rolling: new tasks replace old ones a few at a time, both versions serve traffic during the change. Blue/green: a full new copy starts next to the old one and all traffic switches at once after it's been tested. Canary: a small share of traffic goes to the new version first, and grows only if it behaves. Blue/green's advantage over rolling: the old version stays running and untouched, so switching back is instant, and the new one can be tested with production settings before any user reaches it (at the cost of running both copies during the switch).

**8. Semantic versions after `v1.4.2`.** Bug fix: `v1.4.3`. New optional field (backwards compatible): `v1.5.0`. Removing a field clients use (breaking): `v2.0.0`.
