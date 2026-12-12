#!/usr/bin/env bash
# teardown.sh: reference solution for the Module 0.6 capstone (the debugging lab's draft, fixed).
# Deletes everything build.sh created, found by its tags, in reverse dependency order.
# Safe to re-run: anything already gone is skipped, and a run with nothing left prints "nothing to do".
#
# The two fixes compared with labs/teardown-draft/teardown.sh are marked FIX 1 and FIX 2.
set -euo pipefail

export AWS_REGION=us-east-1
export AWS_DEFAULT_REGION="$AWS_REGION"
NAME="p0-capstone"

log() { echo "teardown: $*" >&2; }
none_to_empty() { grep -v '^None$' || true; }
# retry <command…>: right after an instance is terminated, AWS can take a short while to release its network
# interface, and deletes fail with DependencyViolation. Try up to 6 times, 10 s apart.
retry() {
  local i
  for i in 1 2 3 4 5 6; do
    "$@" && return 0
    [ "$i" -lt 6 ] && { log "not yet possible (often DependencyViolation); retrying in 10 s ($i/6)"; sleep 10; }
  done
  log "still failing after 6 tries: $*"; return 1
}

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
BUCKET="p0-capstone-${ACCOUNT_ID}-${AWS_REGION}"
did_something=no

# 1. The instance: terminate, and WAIT until it is really gone
IDS="$(aws ec2 describe-instances --filters "Name=tag:Name,Values=$NAME-ec2" \
  "Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down" \
  --query 'Reservations[].Instances[].InstanceId' --output text)"
if [ -n "$IDS" ]; then
  log "terminating $IDS"
  aws ec2 terminate-instances --instance-ids $IDS >/dev/null
  # FIX 1: terminate-instances only *starts* termination. Until the instance is "terminated", its network
  # interface still sits in the subnet and still uses the security group, so deleting either fails with
  # DependencyViolation. Wait for it (typically 30-90 s).
  log "waiting for termination"
  aws ec2 wait instance-terminated --instance-ids $IDS
  did_something=yes
fi

# 2. The network, in reverse order of building
VPC_ID="$(aws ec2 describe-vpcs --filters "Name=tag:Name,Values=$NAME" "Name=tag:course,Values=aws-devops-platform" \
  --query 'Vpcs[0].VpcId' --output text | none_to_empty)"
if [ -n "$VPC_ID" ]; then
  did_something=yes
  for sg in $(aws ec2 describe-security-groups --filters "Name=vpc-id,Values=$VPC_ID" \
      --query "SecurityGroups[?GroupName!='default'].GroupId" --output text); do
    log "deleting security group $sg"
    retry aws ec2 delete-security-group --group-id "$sg"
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
    retry aws ec2 delete-subnet --subnet-id "$sn"
  done
  for igw in $(aws ec2 describe-internet-gateways --filters "Name=attachment.vpc-id,Values=$VPC_ID" \
      --query 'InternetGateways[].InternetGatewayId' --output text); do
    log "detaching and deleting $igw"
    retry aws ec2 detach-internet-gateway --internet-gateway-id "$igw" --vpc-id "$VPC_ID"
    aws ec2 delete-internet-gateway --internet-gateway-id "$igw"
  done
  log "deleting VPC $VPC_ID"
  retry aws ec2 delete-vpc --vpc-id "$VPC_ID"
fi
# an internet gateway from an interrupted build.sh run that never got attached
for igw in $(aws ec2 describe-internet-gateways --filters "Name=tag:Name,Values=$NAME-igw" "Name=tag:course,Values=aws-devops-platform" \
    --query 'InternetGateways[?length(Attachments)==`0`].InternetGatewayId' --output text); do
  log "deleting unattached $igw"; aws ec2 delete-internet-gateway --internet-gateway-id "$igw"; did_something=yes
done

# 3. The bucket: delete EVERY version and delete marker, then the bucket
if aws s3api head-bucket --bucket "$BUCKET" >/dev/null 2>&1; then
  did_something=yes
  # FIX 2: versioning is on, so "aws s3 rm --recursive" only hides each object behind a delete marker; the old
  # versions are still in the bucket and delete-bucket fails with BucketNotEmpty. Delete each version by its ID.
  # (Keys written by build.sh contain no spaces, so reading "key version-id" pairs with `read` is safe here.)
  log "deleting all object versions and delete markers in $BUCKET"
  for what in Versions DeleteMarkers; do
    aws s3api list-object-versions --bucket "$BUCKET" --query "$what[].[Key,VersionId]" --output text |
    while read -r key vid; do
      [ -z "$key" ] || [ "$key" = "None" ] && continue
      aws s3api delete-object --bucket "$BUCKET" --key "$key" --version-id "$vid" >/dev/null
    done
  done
  log "deleting bucket $BUCKET"
  aws s3api delete-bucket --bucket "$BUCKET"
fi

if [ "$did_something" = no ]; then log "nothing to do: no p0-capstone resources found"; else log "done"; fi
