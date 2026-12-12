# p0-env.sh — Module 0.5 "re-entry" settings. SOURCE it (don't run it) at the start of every lab:
#
#   source ~/aws-devops-course/phases/phase-0/05-aws-core-cli/labs/p0-env.sh
#
# `source` runs this file inside your current shell, so the variables it sets are still there afterwards.
# Safe to run any number of times. It only reads from AWS; it never creates anything.
# (No `set -e` here on purpose: in a sourced file it would close your terminal on the first error.)

export AWS_PROFILE="${AWS_PROFILE:-p0-admin}"
export AWS_REGION="${AWS_REGION:-us-east-1}"
export LABS="$HOME/aws-devops-course/phases/phase-0/05-aws-core-cli/labs"

mkdir -p "$HOME/p0-aws-core" && cd "$HOME/p0-aws-core" || return 1

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)" || {
  echo "p0-env: not logged in. Run: aws login --profile $AWS_PROFILE  (then source this file again)" >&2
  return 1
}
BUCKET="p0-core-${ACCOUNT_ID}-us-east-1"      # the Lab 3 bucket name (it may not exist yet)

# The Lab 2 instance, if one is running (empty otherwise)
INSTANCE_ID="$(aws ec2 describe-instances \
  --filters Name=tag:Name,Values=p0-core-ec2 Name=instance-state-name,Values=running \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)"
[ "$INSTANCE_ID" = "None" ] && INSTANCE_ID=""
PUBLIC_IP=""
if [ -n "$INSTANCE_ID" ]; then
  PUBLIC_IP="$(aws ec2 describe-instances --instance-ids "$INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"
fi

echo "p0-env: profile=$AWS_PROFILE region=$AWS_REGION folder=$PWD" >&2
echo "p0-env: BUCKET=$BUCKET  INSTANCE_ID=${INSTANCE_ID:-<none running>}  PUBLIC_IP=${PUBLIC_IP:-<none>}" >&2
