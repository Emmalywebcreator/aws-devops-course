#!/usr/bin/env bash
# verify_deploy.sh <env> <image-tag>: did the rollout of <image-tag> to orders-<env> actually stick?
#   ./scripts/verify_deploy.sh dev sha-0123456789ab
# Waits until the service is stable (up to ~10 minutes), then checks the image the service is RUNNING.
# Exit 0: the new image is live. Exit 1: it isn't (e.g. the circuit breaker rolled back). Exit 2: couldn't check.
set -uo pipefail

ENV="${1:?usage: verify_deploy.sh <env> <image-tag>}"
TAG="${2:?usage: verify_deploy.sh <env> <image-tag>}"
CLUSTER="orders-$ENV"; SERVICE="orders-api"
export AWS_REGION="${AWS_REGION:-us-east-1}"

# A release can take a while: a failing one is retried until the circuit breaker trips; a blue/green one
# (2.6) waits for approval (up to 15 minutes) and then a 5-minute bake. Each waiter call gives up after
# 10 minutes, so allow three (30 minutes) before saying "couldn't check".
echo "verify: waiting for $CLUSTER/$SERVICE to settle (up to 30 minutes)" >&2
aws ecs wait services-stable --cluster "$CLUSTER" --services "$SERVICE" \
  || aws ecs wait services-stable --cluster "$CLUSTER" --services "$SERVICE" \
  || aws ecs wait services-stable --cluster "$CLUSTER" --services "$SERVICE" \
  || { echo "verify: the service didn't settle in 30 minutes" >&2; exit 2; }

TD="$(aws ecs describe-services --cluster "$CLUSTER" --services "$SERVICE" --query 'services[0].taskDefinition' --output text)" || exit 2
IMAGE="$(aws ecs describe-task-definition --task-definition "$TD" --query 'taskDefinition.containerDefinitions[0].image' --output text)" || exit 2
echo "verify: running ${TD##*/} with image ${IMAGE##*/}" >&2
aws ecs describe-services --cluster "$CLUSTER" --services "$SERVICE" \
  --query 'services[0].events[0:5].message' --output text | tr '\t' '\n' | sed 's/^/verify:   /' >&2

if [ "${IMAGE##*:}" = "$TAG" ]; then
  echo "verify: OK, $TAG is live"
  exit 0
fi
echo "verify: FAILED, expected $TAG but the service runs ${IMAGE##*:} (rolled back?)"
exit 1
