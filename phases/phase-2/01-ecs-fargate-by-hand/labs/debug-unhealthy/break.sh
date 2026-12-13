#!/usr/bin/env bash
# Module 2.1 debugging lab: "the service is running, but the load balancer says no".
# Learners: run this, don't read it first. The diagnosis is in ../../solutions/debugging-lab.md.
#
# It simulates a teammate who "tightened security" on the app's security group. It changes ONE thing in AWS
# and creates nothing (no extra cost beyond what's already running). Needs your AWS session.
set -euo pipefail

NAME="orders-byhand"
VPC_ID="$(aws ec2 describe-vpcs --filters Name=tag:Name,Values=$NAME-vpc --query 'Vpcs[0].VpcId' --output text)"
[ "$VPC_ID" != "None" ] || { echo "No $NAME-vpc: do Labs 1-3 first." >&2; exit 1; }
APP_SG="$(aws ec2 describe-security-groups --filters Name=vpc-id,Values=$VPC_ID Name=group-name,Values=$NAME-app-sg --query 'SecurityGroups[0].GroupId' --output text)"
ALB_SG="$(aws ec2 describe-security-groups --filters Name=vpc-id,Values=$VPC_ID Name=group-name,Values=$NAME-alb-sg --query 'SecurityGroups[0].GroupId' --output text)"
aws ecs describe-services --cluster "$NAME" --services orders-api --query 'services[0].status' --output text | grep -q ACTIVE \
  || { echo "The orders-api service isn't running: do Lab 3 first." >&2; exit 1; }

aws ec2 revoke-security-group-ingress --group-id "$APP_SG" \
  --ip-permissions "IpProtocol=tcp,FromPort=8000,ToPort=8000,UserIdGroupPairs=[{GroupId=$ALB_SG}]" >/dev/null
echo "Done: a teammate just 'tightened' the app's security group." >&2
echo "Give it 1-2 minutes, then: curl -s -o /dev/null -w '%{http_code}\n' -m 30 \"http://\$ALB_DNS/health\"" >&2
