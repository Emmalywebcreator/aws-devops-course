#!/usr/bin/env bash
# teardown-byhand.sh — delete EVERYTHING module 2.1 creates, in dependency order. Safe to re-run:
# anything already gone is skipped. Needs your AWS session (the module's "every new terminal" lines).
#
#   bash ~/aws-devops-course/phases/phase-2/01-ecs-fargate-by-hand/labs/teardown-byhand.sh
#
# It ends with "done" only if every step worked; otherwise "INCOMPLETE" (exit 1): wait a few minutes and run it again.
set -uo pipefail   # no -e: one missing resource must not stop the rest of the cleanup

export AWS_REGION="${AWS_REGION:-us-east-1}"
NAME="orders-byhand"
P0_SOLUTIONS="$HOME/aws-devops-course/phases/phase-0/05-aws-core-cli/solutions"
FAILED=0
log()  { echo "teardown: $*" >&2; }
fail() { echo "teardown: PROBLEM: $*" >&2; FAILED=1; }
none() { [ "$1" = "None" ] && echo "" || echo "$1"; }

# 1. The service: scale to 0, delete, wait until it's INACTIVE (that also stops its tasks).
#    A service already being deleted (DRAINING, from an interrupted run) is just waited for.
STATUS="$(none "$(aws ecs describe-services --cluster "$NAME" --services orders-api --query 'services[0].status' --output text 2>/dev/null)")"
if [ "$STATUS" = "ACTIVE" ]; then
  log "deleting service orders-api"
  aws ecs update-service --cluster "$NAME" --service orders-api --desired-count 0 >/dev/null || fail "scaling the service to 0"
  aws ecs delete-service --cluster "$NAME" --service orders-api --force >/dev/null || fail "deleting the service"
  STATUS="DRAINING"
fi
if [ "$STATUS" = "DRAINING" ]; then
  log "waiting for the service to finish deleting"
  aws ecs wait services-inactive --cluster "$NAME" --services orders-api || fail "the service is still draining"
fi

# 2. Any task still running in the cluster (e.g. Lab 2's one-off task)
TASKS="$(aws ecs list-tasks --cluster "$NAME" --query 'taskArns' --output text 2>/dev/null | grep -v '^None$' || true)"
if [ -n "$TASKS" ]; then
  log "stopping tasks"
  for t in $TASKS; do aws ecs stop-task --cluster "$NAME" --task "$t" >/dev/null || fail "stopping $t"; done
  aws ecs wait tasks-stopped --cluster "$NAME" --tasks $TASKS || fail "tasks still stopping"
fi

# 3. The load balancer (its listener goes with it), then the target group
ALB_ARN="$(none "$(aws elbv2 describe-load-balancers --names $NAME-alb --query 'LoadBalancers[0].LoadBalancerArn' --output text 2>/dev/null)")"
if [ -n "$ALB_ARN" ]; then
  log "deleting load balancer"
  aws elbv2 delete-load-balancer --load-balancer-arn "$ALB_ARN" || fail "deleting the load balancer"
  aws elbv2 wait load-balancers-deleted --load-balancer-arns "$ALB_ARN" || fail "the load balancer is still deleting"
fi
TG_ARN="$(none "$(aws elbv2 describe-target-groups --names $NAME-tg --query 'TargetGroups[0].TargetGroupArn' --output text 2>/dev/null)")"
if [ -n "$TG_ARN" ]; then
  log "deleting target group"
  aws elbv2 delete-target-group --target-group-arn "$TG_ARN" || fail "deleting the target group (still in use?)"
fi

# 4. Task definitions (free, but tidy): deregister every ACTIVE revision, then delete every INACTIVE one
for td in $(aws ecs list-task-definitions --family-prefix "$NAME" --status ACTIVE --query 'taskDefinitionArns' --output text 2>/dev/null | grep -v '^None$'); do
  aws ecs deregister-task-definition --task-definition "$td" >/dev/null || fail "deregistering $td"
done
for td in $(aws ecs list-task-definitions --family-prefix "$NAME" --status INACTIVE --query 'taskDefinitionArns' --output text 2>/dev/null | grep -v '^None$'); do
  log "deleting $td"
  aws ecs delete-task-definitions --task-definitions "$td" >/dev/null || fail "deleting $td"
done

# 5. The cluster
if aws ecs describe-clusters --clusters "$NAME" --query 'clusters[?status==`ACTIVE`].clusterName' --output text 2>/dev/null | grep -q "$NAME"; then
  log "deleting cluster"
  aws ecs delete-cluster --cluster "$NAME" >/dev/null || fail "deleting the cluster"
fi

# 6. Logs and the task execution role
if aws logs describe-log-groups --log-group-name-prefix "/ecs/$NAME" --query 'logGroups[].logGroupName' --output text 2>/dev/null | grep -q .; then
  log "deleting log group"
  aws logs delete-log-group --log-group-name "/ecs/$NAME" || fail "deleting the log group"
fi
if aws iam get-role --role-name "$NAME-task-exec" >/dev/null 2>&1; then
  log "deleting role $NAME-task-exec"
  aws iam detach-role-policy --role-name "$NAME-task-exec" \
    --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy 2>/dev/null
  aws iam delete-role --role-name "$NAME-task-exec" || fail "deleting the role"
fi

# 7. The network: wait for the ALB's and tasks' network interfaces to be released, then the
#    security groups (app-sg first: it refers to alb-sg), then the VPC with 0.5's vpc-down.sh
VPC_ID="$(none "$(aws ec2 describe-vpcs --filters Name=tag:Name,Values=$NAME-vpc --query 'Vpcs[0].VpcId' --output text)")"
if [ -n "$VPC_ID" ]; then
  n=1
  for i in $(seq 1 30); do
    n="$(aws ec2 describe-network-interfaces --filters Name=vpc-id,Values="$VPC_ID" --query 'length(NetworkInterfaces)' --output text)"
    [ "$n" = "0" ] && break
    log "waiting for $n network interface(s) to be released ($i/30, 10 s each)"; sleep 10
  done
  if [ "$n" != "0" ]; then
    fail "$n network interface(s) still in the VPC after 5 minutes; leaving the network for the next run"
  else
    for g in "$NAME-app-sg" "$NAME-alb-sg"; do
      id="$(none "$(aws ec2 describe-security-groups --filters Name=vpc-id,Values=$VPC_ID Name=group-name,Values=$g --query 'SecurityGroups[0].GroupId' --output text)")"
      [ -n "$id" ] && { log "deleting security group $g"; aws ec2 delete-security-group --group-id "$id" || fail "deleting $g"; }
    done
    log "deleting the VPC (0.5's vpc-down.sh)"
    VPC_NAME="$NAME-vpc" bash "$P0_SOLUTIONS/vpc-down.sh" || fail "vpc-down.sh"
  fi
fi

if [ "$FAILED" -eq 0 ]; then
  log "done. Now run the module's confirmation commands (section 9)."
else
  log "INCOMPLETE: some steps didn't finish (see PROBLEM lines). Wait a few minutes and run this script again."
  exit 1
fi
