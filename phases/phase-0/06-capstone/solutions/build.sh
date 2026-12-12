#!/usr/bin/env bash
# build.sh: reference solution for the Module 0.6 capstone. Run it from the root of your p0-capstone repo.
#
# Builds, in us-east-1, with the AWS CLI only:
#   a VPC + internet gateway + ONE public subnet + a route table (0.0.0.0/0 -> IGW),
#   a security group allowing TCP 8000 from YOUR public IPv4 /32 only,
#   an S3 bucket for logs (versioning on, public access blocked),
#   one t3.micro instance (Amazon Linux 2023, IMDSv2 required, no key pair) running orders-api under systemd.
# Every resource is tagged Name=p0-capstone[-part], course=aws-devops-platform, phase=0.
# No NAT gateway, no Elastic IP: the instance gets an auto-assigned public IPv4 address.
#
# Idempotent: every resource is looked up by its tags first, so a second run creates nothing new and prints
# the same IDs. Progress goes to stderr; the result goes to stdout as KEY=VALUE lines, so
#   eval "$(./build.sh)"
# sets BUCKET, INSTANCE_ID, PUBLIC_IP, APP_URL (and the network IDs) in your shell.
set -euo pipefail

export AWS_REGION=us-east-1            # the Phase 0 gate checks us-east-1; this script does not take another region
export AWS_DEFAULT_REGION="$AWS_REGION"
NAME="p0-capstone"
VPC_CIDR="10.60.0.0/16"
SUBNET_CIDR="10.60.1.0/24"
APP_PORT=8000
TAGS="{Key=course,Value=aws-devops-platform},{Key=phase,Value=0}"

log() { echo "build: $*" >&2; }
none_to_empty() { grep -v '^None$' || true; }   # --output text prints "None" when a query finds nothing
tagspec() { echo "ResourceType=$1,Tags=[{Key=Name,Value=$2},$TAGS]"; }

# ---- 0. Preconditions ---------------------------------------------------------------------------
[ -f app/orders_api.py ] && [ -f deploy/orders-api.service ] || {
  log "run me from the root of your p0-capstone repo (needs app/orders_api.py and deploy/orders-api.service)"; exit 1; }
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)" || {
  log "not logged in: run  aws login --profile \$AWS_PROFILE"; exit 1; }
BUCKET="p0-capstone-${ACCOUNT_ID}-${AWS_REGION}"
MY_IP="${MY_IP:-$(curl -4 -s -m 10 https://checkip.amazonaws.com | tr -d '[:space:]' || true)}"
[[ "$MY_IP" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || { log "could not find your public IPv4 address (got '$MY_IP')"; exit 1; }
APP_VERSION="$(git rev-parse --short HEAD 2>/dev/null || echo dev)"

# Keep a copy of everything printed to stderr, to upload to the bucket at the end.
RUN_LOG="$(mktemp)"
USERDATA=""
trap 'rm -f "$RUN_LOG" "$USERDATA"' EXIT          # remove the temp files even if the script fails part-way
exec 3>&2                                         # keep the real stderr as fd 3
exec 2> >(tee -a "$RUN_LOG" >&3)
log "$(date -u +%Y-%m-%dT%H:%M:%SZ) account=$ACCOUNT_ID region=$AWS_REGION my_ip=$MY_IP app_version=$APP_VERSION"

# ---- 1. VPC ------------------------------------------------------------------------------------
VPC_ID="$(aws ec2 describe-vpcs --filters "Name=tag:Name,Values=$NAME" "Name=tag:course,Values=aws-devops-platform" \
  --query 'Vpcs[0].VpcId' --output text | none_to_empty)"
if [ -z "$VPC_ID" ]; then
  log "creating VPC $VPC_CIDR"
  VPC_ID="$(aws ec2 create-vpc --cidr-block "$VPC_CIDR" --tag-specifications "$(tagspec vpc "$NAME")" \
    --query Vpc.VpcId --output text)" || exit 1
  aws ec2 wait vpc-available --vpc-ids "$VPC_ID"
fi
aws ec2 modify-vpc-attribute --vpc-id "$VPC_ID" --enable-dns-hostnames '{"Value":true}'   # safe to repeat

# ---- 2. Internet gateway, attached --------------------------------------------------------------
IGW_ID="$(aws ec2 describe-internet-gateways --filters "Name=attachment.vpc-id,Values=$VPC_ID" \
  --query 'InternetGateways[0].InternetGatewayId' --output text | none_to_empty)"
if [ -z "$IGW_ID" ]; then
  # one we created on an earlier, interrupted run but never attached?
  IGW_ID="$(aws ec2 describe-internet-gateways --filters "Name=tag:Name,Values=$NAME-igw" "Name=tag:course,Values=aws-devops-platform" \
    --query 'InternetGateways[?length(Attachments)==`0`] | [0].InternetGatewayId' --output text | none_to_empty)"
  if [ -z "$IGW_ID" ]; then
    log "creating internet gateway"
    IGW_ID="$(aws ec2 create-internet-gateway --tag-specifications "$(tagspec internet-gateway "$NAME-igw")" \
      --query InternetGateway.InternetGatewayId --output text)" || exit 1
  fi
  aws ec2 attach-internet-gateway --internet-gateway-id "$IGW_ID" --vpc-id "$VPC_ID"
fi

# ---- 3. One public subnet -----------------------------------------------------------------------
SUBNET_ID="$(aws ec2 describe-subnets --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Name,Values=$NAME-public" \
  --query 'Subnets[0].SubnetId' --output text | none_to_empty)"
if [ -z "$SUBNET_ID" ]; then
  AZ="$(aws ec2 describe-availability-zones --filters Name=state,Values=available Name=zone-type,Values=availability-zone \
    --query 'sort_by(AvailabilityZones,&ZoneName)[0].ZoneName' --output text)"
  log "creating public subnet $SUBNET_CIDR in $AZ"
  SUBNET_ID="$(aws ec2 create-subnet --vpc-id "$VPC_ID" --cidr-block "$SUBNET_CIDR" --availability-zone "$AZ" \
    --tag-specifications "$(tagspec subnet "$NAME-public")" --query Subnet.SubnetId --output text)" || exit 1
fi
aws ec2 modify-subnet-attribute --subnet-id "$SUBNET_ID" --map-public-ip-on-launch   # instances get a public IPv4

# ---- 4. Route table: 0.0.0.0/0 -> IGW, associated with the subnet -------------------------------
RTB_ID="$(aws ec2 describe-route-tables --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Name,Values=$NAME-rtb" \
  --query 'RouteTables[0].RouteTableId' --output text | none_to_empty)"
if [ -z "$RTB_ID" ]; then
  log "creating route table"
  RTB_ID="$(aws ec2 create-route-table --vpc-id "$VPC_ID" --tag-specifications "$(tagspec route-table "$NAME-rtb")" \
    --query RouteTable.RouteTableId --output text)" || exit 1
fi
HAS_DEFAULT="$(aws ec2 describe-route-tables --route-table-ids "$RTB_ID" \
  --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'].GatewayId" --output text)"
[ -n "$HAS_DEFAULT" ] || aws ec2 create-route --route-table-id "$RTB_ID" --destination-cidr-block 0.0.0.0/0 --gateway-id "$IGW_ID" >/dev/null
ASSOC="$(aws ec2 describe-route-tables --route-table-ids "$RTB_ID" \
  --query "RouteTables[0].Associations[?SubnetId=='$SUBNET_ID'].RouteTableAssociationId" --output text)"
[ -n "$ASSOC" ] || aws ec2 associate-route-table --route-table-id "$RTB_ID" --subnet-id "$SUBNET_ID" >/dev/null

# ---- 5. Security group: TCP 8000 from my /32 only ---------------------------------------------
SG_ID="$(aws ec2 describe-security-groups --filters "Name=vpc-id,Values=$VPC_ID" "Name=group-name,Values=$NAME-sg" \
  --query 'SecurityGroups[0].GroupId' --output text | none_to_empty)"
if [ -z "$SG_ID" ]; then
  log "creating security group"
  SG_ID="$(aws ec2 create-security-group --group-name "$NAME-sg" --description "p0 capstone: orders-api from my IP only" \
    --vpc-id "$VPC_ID" --tag-specifications "$(tagspec security-group "$NAME-sg")" --query GroupId --output text)" || exit 1
fi
# exactly one source allowed on the app port: my current address. Remove any other (an old Wi-Fi address).
for cidr in $(aws ec2 describe-security-groups --group-ids "$SG_ID" \
    --query "SecurityGroups[0].IpPermissions[?FromPort==\`$APP_PORT\`].IpRanges[].CidrIp" --output text); do
  if [ "$cidr" != "$MY_IP/32" ]; then
    log "removing old rule for $cidr"
    aws ec2 revoke-security-group-ingress --group-id "$SG_ID" --protocol tcp --port "$APP_PORT" --cidr "$cidr" >/dev/null
  fi
done
if ! aws ec2 describe-security-groups --group-ids "$SG_ID" \
    --query "SecurityGroups[0].IpPermissions[?FromPort==\`$APP_PORT\`].IpRanges[].CidrIp" --output text | grep -qx "$MY_IP/32"; then
  log "allowing TCP $APP_PORT from $MY_IP/32"
  aws ec2 authorize-security-group-ingress --group-id "$SG_ID" --protocol tcp --port "$APP_PORT" --cidr "$MY_IP/32" >/dev/null
fi

# ---- 6. S3 bucket for logs ---------------------------------------------------------------------
if aws s3api head-bucket --bucket "$BUCKET" >/dev/null 2>&1; then
  log "bucket $BUCKET already exists"
else
  log "creating bucket $BUCKET"
  aws s3api create-bucket --bucket "$BUCKET" >/dev/null      # us-east-1 takes no LocationConstraint
  aws s3api wait bucket-exists --bucket "$BUCKET"
fi
aws s3api put-bucket-tagging --bucket "$BUCKET" --tagging "TagSet=[{Key=Name,Value=$NAME-logs},$TAGS]"
aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled

# ---- 7. The instance, running orders-api -------------------------------------------------------
INSTANCE_ID="$(aws ec2 describe-instances --filters "Name=tag:Name,Values=$NAME-ec2" "Name=vpc-id,Values=$VPC_ID" \
  "Name=instance-state-name,Values=pending,running" --query 'Reservations[0].Instances[0].InstanceId' --output text | none_to_empty)"
if [ -z "$INSTANCE_ID" ]; then
  AMI_ID="$(aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
    --query Parameter.Value --output text)"
  log "launching instance from $AMI_ID (write this AMI ID in your evidence file)"
  USERDATA="$(mktemp)"
  APP_B64="$(base64 < app/orders_api.py | tr -d '\n')"
  UNIT_B64="$(sed "s/__APP_VERSION__/$APP_VERSION/" deploy/orders-api.service | base64 | tr -d '\n')"
  cat > "$USERDATA" <<EOF
#!/bin/bash
# runs once, as root, on first boot
set -euxo pipefail
mkdir -p /opt/orders-api
echo '$APP_B64' | base64 -d > /opt/orders-api/orders_api.py
echo '$UNIT_B64' | base64 -d > /etc/systemd/system/orders-api.service
chmod 755 /opt/orders-api && chmod 644 /opt/orders-api/orders_api.py
systemctl daemon-reload
systemctl enable --now orders-api
EOF
  INSTANCE_ID="$(aws ec2 run-instances --image-id "$AMI_ID" --instance-type t3.micro --count 1 \
    --subnet-id "$SUBNET_ID" --security-group-ids "$SG_ID" --metadata-options HttpTokens=required \
    --user-data "file://$USERDATA" \
    --tag-specifications "$(tagspec instance "$NAME-ec2")" "$(tagspec volume "$NAME-ec2")" "$(tagspec network-interface "$NAME-ec2")" \
    --query 'Instances[0].InstanceId' --output text)" || exit 1
else
  log "instance $INSTANCE_ID already exists (a re-run does not redeploy the app: run teardown.sh, then build.sh)"
fi
aws ec2 wait instance-running --instance-ids "$INSTANCE_ID"
PUBLIC_IP="$(aws ec2 describe-instances --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' --output text | none_to_empty)"
[ -n "$PUBLIC_IP" ] || { log "instance $INSTANCE_ID has no public address: is map-public-ip-on-launch on for the subnet?"; exit 1; }
APP_URL="http://$PUBLIC_IP:$APP_PORT"

# ---- 8. Wait until the app answers (first boot takes 1-3 minutes) --------------------------------
log "waiting for $APP_URL/health"
for i in $(seq 1 30); do
  if curl -fsS -m 3 "$APP_URL/health" >/dev/null 2>&1; then log "app is up"; break; fi
  [ "$i" -eq 30 ] && log "WARNING: no answer after 5 minutes. Look at the boot log: aws ec2 get-console-output --instance-id $INSTANCE_ID --latest --output text"
  sleep 10
done

# ---- 9. Keep this run's log in the bucket (same key every run, so versioning keeps each run) ------
exec 2>&3; sleep 1                                # stop copying stderr, and let tee finish writing the log
aws s3api put-object --bucket "$BUCKET" --key build-logs/latest.log --body "$RUN_LOG" >/dev/null

# ---- Result, on stdout --------------------------------------------------------------------------
cat <<OUT
VPC_ID=$VPC_ID
IGW_ID=$IGW_ID
SUBNET_ID=$SUBNET_ID
RTB_ID=$RTB_ID
SG_ID=$SG_ID
BUCKET=$BUCKET
INSTANCE_ID=$INSTANCE_ID
PUBLIC_IP=$PUBLIC_IP
APP_URL=$APP_URL
OUT
