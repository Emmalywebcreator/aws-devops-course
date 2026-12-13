# Solution · 2.5 debugging lab: "the deploy check says OK, but /version disagrees"

> Not linked from the module. Try it first.

## The cause

The teammate set the repository back to **MUTABLE**, moved the tag dev runs (`$NEW`) onto a different, older image, and forced a new deployment. When a deployment starts, ECS looks the tag up and runs whatever digest it points to *now*: the older image. The task definition still says `…:$NEW`, so everything that only reads tags (the task definition, Terraform's state, `verify_deploy.sh`) says all is well. Only the digest, and the app itself, tell the truth.

## Diagnosis path

**1. Why the check passes.** `verify_deploy.sh` compares the **tag** in the running task definition with the tag you expected. Both still say `$NEW`. It never looks at bytes.

**2. What runs, and what should run:**

```bash
TASK="$(aws ecs list-tasks --cluster orders-dev --service-name orders-api --query 'taskArns[0]' --output text)"
aws ecs describe-tasks --cluster orders-dev --tasks "$TASK" --query 'tasks[0].containers[0].imageDigest' --output text   # what runs
aws ecr describe-images --repository-name aws-devops-platform --image-ids imageTag="$NEW" \
  --query 'imageDetails[0].imageDigest' --output text                                                                    # where the tag points NOW (same: the tag moved)
```

What `$NEW` *should* be:
- the **Deploy run summary** for that commit (Lab 2's **Record the image digest**): `` `sha-…` = `sha256:…` ``;
- in ECR, the original image is still there, now **untagged** (the lifecycle deletes untagged images after 7 days):

```bash
aws ecr describe-images --repository-name aws-devops-platform --filter tagStatus=UNTAGGED \
  --query 'imageDetails[].[imagePushedAt,imageDigest]' --output text
```

The two digests differ: the tag moved.

**3. How it could move.** Immutable tags can't move, so the setting must have changed:

```bash
terraform -chdir=infra/bootstrap plan
#   ~ resource "aws_ecr_repository" "app" {
#       ~ image_tag_mutability = "MUTABLE" -> "IMMUTABLE"
#   Plan: 0 to add, 1 to change, 0 to destroy.
```

## The fix (order matters)

While the repository is still mutable, put the tag back on the right image, run it, *then* lock it again:

```bash
GOOD=sha256:…        # from the Deploy run summary
MANIFEST="$(aws ecr batch-get-image --repository-name aws-devops-platform --image-ids imageDigest="$GOOD" --query 'images[0].imageManifest' --output text)"
MEDIA="$(aws ecr batch-get-image --repository-name aws-devops-platform --image-ids imageDigest="$GOOD" --query 'images[0].imageManifestMediaType' --output text)"
aws ecr put-image --repository-name aws-devops-platform --image-tag "$NEW" --image-manifest "$MANIFEST" --image-manifest-media-type "$MEDIA"
aws ecs update-service --cluster orders-dev --service orders-api --force-new-deployment > /dev/null
aws ecs wait services-stable --cluster orders-dev --services orders-api
terraform -chdir=infra/bootstrap apply          # back to IMMUTABLE, as the code says
```

If you lock first (`apply` before moving the tag back), `put-image` fails with `ImageTagAlreadyExistsException`: the wrong image is now *permanently* `$NEW`. Recovering from that means deleting the tag (`aws ecr batch-delete-image --image-ids imageTag=$NEW`, allowed even when immutable) and then putting it back as above.

**Not fixes:**
- `terraform apply -var image_tag=$NEW` on dev: the plan shows **no changes** (state and task definition already say `$NEW`). Terraform can't see digests here.
- Re-running the Deploy run: `publish` finds `$NEW` "already published" and skips the build (Lab 2), then deploys the wrong image again. Idempotency trusts the tag.
- Releasing or deploying a new version and moving on: dev runs the right code, but `$NEW` stays a lie for anyone who rolls back to it.

## Model explanation

Someone had made the repository's tags mutable again and moved `$NEW` onto an older image, so a forced redeployment ran different code under the same tag (the task's `imageDigest` didn't match the digest in the Deploy run summary, `/version` reported another commit, and `terraform plan` on `bootstrap` showed `MUTABLE -> IMMUTABLE`); I put `$NEW` back on the original digest, redeployed, and restored immutability with `terraform apply`.
