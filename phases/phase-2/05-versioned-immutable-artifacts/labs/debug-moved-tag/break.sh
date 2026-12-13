#!/usr/bin/env bash
# Module 2.5 debugging lab: "the deploy check says OK, but /version disagrees".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# It simulates a teammate who "just quickly" pushed a different build over the tag dev runs, after switching
# the repository back to MUTABLE in the console, then restarted the service. It changes ECR tags and the
# repository setting, and starts a new deployment of the same task definition. No new resources.
# Needs: dev up (Lab 4), your AWS session, and at least two sha-… images in ECR.
set -euo pipefail

REPO="aws-devops-platform"; CLUSTER="orders-dev"; SERVICE="orders-api"
TD="$(aws ecs describe-services --cluster "$CLUSTER" --services "$SERVICE" --query 'services[0].taskDefinition' --output text)"
[ "$TD" != "None" ] || { echo "dev isn't up: bring it up first (Lab 4)." >&2; exit 1; }
LIVE_TAG="$(aws ecs describe-task-definition --task-definition "$TD" --query 'taskDefinition.containerDefinitions[0].image' --output text)"
LIVE_TAG="${LIVE_TAG##*:}"
LIVE_DIGEST="$(aws ecr describe-images --repository-name "$REPO" --image-ids imageTag="$LIVE_TAG" --query 'imageDetails[0].imageDigest' --output text)"

# The oldest sha-… image with different contents.
OTHER_DIGEST="$(aws ecr describe-images --repository-name "$REPO" --filter tagStatus=TAGGED \
  --query "sort_by(imageDetails,&imagePushedAt)[?imageDigest!='$LIVE_DIGEST'] | [?contains(join(',',imageTags),'sha-')] | [0].imageDigest" --output text)"
[ "$OTHER_DIGEST" != "None" ] || { echo "Need a second sha-… image in ECR: merge one more change first." >&2; exit 1; }

MANIFEST="$(aws ecr batch-get-image --repository-name "$REPO" --image-ids imageDigest="$OTHER_DIGEST" --query 'images[0].imageManifest' --output text)"
MEDIA="$(aws ecr batch-get-image --repository-name "$REPO" --image-ids imageDigest="$OTHER_DIGEST" --query 'images[0].imageManifestMediaType' --output text)"

aws ecr put-image-tag-mutability --repository-name "$REPO" --image-tag-mutability MUTABLE > /dev/null
aws ecr put-image --repository-name "$REPO" --image-tag "$LIVE_TAG" --image-manifest "$MANIFEST" --image-manifest-media-type "$MEDIA" > /dev/null
aws ecs update-service --cluster "$CLUSTER" --service "$SERVICE" --force-new-deployment > /dev/null
echo "Done: a teammate moved $LIVE_TAG and restarted the service. Give it 3–5 minutes, then check dev as you normally would." >&2
