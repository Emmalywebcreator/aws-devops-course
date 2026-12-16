# Solution · 3.6 debugging lab: "a green plan for an image that doesn't exist"

> Not linked from the module. Try it first.

## The cause

The promotion PR changed `infra/envs/staging/release.auto.tfvars` to a build tag that isn't in ECR: a tag in the right format (`sha-` + 12 hex characters), for an image that expired (ECR keeps only the 10 newest `sha-*` builds, 2.5) or was mistyped.

To Terraform, `image_tag` is only a string. The plan builds a new task definition whose `image` is `…/aws-devops-platform:sha-…`, and that plan is valid: nothing in a plan asks ECR whether the image exists. CI's plan was green, the reviewer saw a one-line change in the format they expected, and `apply` succeeded.

The failure only happens when ECS tries to **start** a task:

1. The new (green) tasks can't pull the image: `CannotPullContainerError … not found`.
2. They never become healthy, so the deployment never reaches the approval step. That's why `approve.sh` keeps saying it isn't waiting.
3. The circuit breaker (2.3) stops the deployment and rolls back to the last one that worked.
4. Staging stays up on the old release, and `verify_deploy.sh` reports `FAILED`.

Users were never affected: blue/green kept them on blue the whole time. That's the safety net working; the hole is earlier, in review.

## Diagnosis path

**1. What ECS says.** The events and a stopped task explain it; the plan can't:

```bash
aws ecs describe-services --cluster orders-staging --services orders-api \
  --query 'services[0].events[0:6].message' --output text | tr '\t' '\n'
# … (deployment …) failed … circuit breaker … rolling back …
TASK="$(aws ecs list-tasks --cluster orders-staging --service-name orders-api --desired-status STOPPED --query 'taskArns[0]' --output text)"
aws ecs describe-tasks --cluster orders-staging --tasks "$TASK" --query 'tasks[0].[stoppedReason,containers[0].reason]' --output text
# CannotPullContainerError: … aws-devops-platform:sha-…: not found
```

**2. Prove it with one ECR command:**

```bash
TAG="$(sed -E 's/.*"(.*)".*/\1/' infra/envs/staging/release.auto.tfvars)"
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag="$TAG"
# An error occurred (ImageNotFoundException) … The image with imageId {imageTag:'sha-…'} does not exist
```

**3. Why everyone missed it:**

- **The plan** compares code with state and AWS's resources. An image tag is just text to it.
- **The reviewer** checked the format, not the registry.
- **CI** ran the plan. It never asked ECR.

Also, a promotion should name a **release** (`v…`, kept 30 deep), not a build (3.1): this one broke that rule too.

## The fix

**Staging:** put a real release back and apply it.

```bash
git switch main && git branch -D promote/hotfix-candidate
./scripts/tf_plan.sh staging | grep -E '^Plan:|No changes'   # main's file: a replace back to the old release
terraform -chdir=infra/envs/staging apply && ./scripts/approve.sh staging continue
./scripts/verify_deploy.sh staging "$(sed -E 's/.*"(.*)".*/\1/' infra/envs/staging/release.auto.tfvars)"
```

(The plan still shows a change: state holds the bad revision Terraform registered, even though ECS rolled the service back. Applying puts state, the task definition and the service in agreement again.)

**The next time:** make the plan job ask ECR. In `scripts/tf_plan.sh`, inside the `if [ -f "$DIR/release.auto.tfvars" ]` branch, before the `echo "planning …"` line:

```bash
  REL="$(sed -nE 's/^image_tag *= *"([^"]+)".*/\1/p' "$DIR/release.auto.tfvars")"
  # 3.6: a plan can't see whether the image exists. Check first, so a promotion of a missing image
  # (expired, mistyped, never released) fails here, in the PR, instead of on the deployment.
  aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag="$REL" >/dev/null 2>&1 \
    || { echo "tf_plan: $ENV's release.auto.tfvars pins '$REL', which isn't in ECR (expired, mistyped or never released)" >&2; exit 1; }
```

The PR's `plan (staging)` job (3.1) now fails with that message, before anyone applies. `gha-plan` already has `ecr:DescribeImages` (it's in the shared read list since 2.3). Exit `1` is "error" in `tf_plan.sh`'s codes, which is right: you can't plan a release that doesn't exist.

A stronger version would also check that the tag starts with `v`, enforcing 3.1's "promote releases, not builds" rule.

## Model one-sentence explanation

> The promotion pinned `sha-…`, an image ECR no longer had, so ECS couldn't pull it (`CannotPullContainerError`; `aws ecr describe-images` → `ImageNotFoundException`). The plan, review and CI all passed because Terraform treats an image tag as plain text.

The incident note's action: `tf_plan.sh` now checks ECR before planning a promotion.
