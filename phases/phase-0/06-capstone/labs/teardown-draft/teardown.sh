#!/usr/bin/env bash
# teardown.sh: FIRST DRAFT. Deletes everything build.sh created, found by its tags.
#
# Module 0.6: this draft is the starting point of the debugging lab. Copy it into your repo and run it
# against a real stack built by your build.sh. Don't "fix" it before you've run it and read the error.
set -euo pipefail

export AWS_REGION=us-east-1
export AWS_DEFAULT_REGION="$AWS_REGION"
NAME="p0-capstone"

log() { echo "teardown: $*" >&2; }
none_to_empty() { grep -v '^None$' || true; }

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
BUCKET="p0-capstone-${ACCOUNT_ID}-${AWS_REGION}"

# 1. The instance
IDS="$(aws ec2 describe-instances --filters "Name=tag:Name,Values=$NAME-ec2" \
  "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId' --output text)"
if [ -n "$IDS" ]; then
  log "terminating $IDS"
  aws ec2 terminate-instances --instance-ids $IDS >/dev/null
fi

# 2. The network
VPC_ID="$(aws ec2 describe-vpcs --filters "Name=tag:Name,Values=$NAME" "Name=tag:course,Values=aws-devops-platform" \
  --query 'Vpcs[0].VpcId' --output text | none_to_empty)"
if [ -n "$VPC_ID" ]; then
  for sg in $(aws ec2 describe-security-groups --filters "Name=vpc-id,Values=$VPC_ID" \
      --query "SecurityGroups[?GroupName!='default'].GroupId" --output text); do
    log "deleting security group $sg"
    aws ec2 delete-security-group --group-id "$sg"
  done
  for rtb in $(aws ec2 describe-route-tables --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Name,Values=$NAME-rtb" \
      --query 'RouteTables[].RouteTableId' --output text); do
    for assoc in $(aws ec2 describe-route-tables --route-table-ids "$rtb" \
        --query 'RouteTables[0].Associations[].RouteTableAssociationId' --output text); do
      aws ec2 disassociate-route-table --association-id "$assoc"
    done
    log "deleting route table $rtb"
    aws ec2 delete-route-table --route-table-id "$rtb"
  done
  for sn in $(aws ec2 describe-subnets --filters "Name=vpc-id,Values=$VPC_ID" --query 'Subnets[].SubnetId' --output text); do
    log "deleting subnet $sn"
    aws ec2 delete-subnet --subnet-id "$sn"
  done
  for igw in $(aws ec2 describe-internet-gateways --filters "Name=attachment.vpc-id,Values=$VPC_ID" \
      --query 'InternetGateways[].InternetGatewayId' --output text); do
    log "detaching and deleting $igw"
    aws ec2 detach-internet-gateway --internet-gateway-id "$igw" --vpc-id "$VPC_ID"
    aws ec2 delete-internet-gateway --internet-gateway-id "$igw"
  done
  log "deleting VPC $VPC_ID"
  aws ec2 delete-vpc --vpc-id "$VPC_ID"
fi

# 3. The bucket: empty it, then delete it
if aws s3api head-bucket --bucket "$BUCKET" >/dev/null 2>&1; then
  log "emptying and deleting bucket $BUCKET"
  aws s3 rm "s3://$BUCKET" --recursive >/dev/null
  aws s3api delete-bucket --bucket "$BUCKET"
fi

log "done"
