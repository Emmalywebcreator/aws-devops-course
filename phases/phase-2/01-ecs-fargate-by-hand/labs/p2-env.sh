# p2-env.sh — Module 2.1 "re-entry" settings. SOURCE it (don't run it) at the start of every lab:
#
#   source ~/aws-devops-course/phases/phase-2/01-ecs-fargate-by-hand/labs/p2-env.sh
#
# It only READS from AWS (finds everything by name) and never creates anything. Safe to run any number of times.
# (No `set -e` on purpose: in a sourced file it would close your terminal on the first error.)

export AWS_PROFILE="${AWS_PROFILE:-p0-admin}"
export AWS_REGION="${AWS_REGION:-us-east-1}"
export LABS="$HOME/aws-devops-course/phases/phase-2/01-ecs-fargate-by-hand/labs"
export P0_SOLUTIONS="$HOME/aws-devops-course/phases/phase-0/05-aws-core-cli/solutions"

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)" || {
  echo "p2-env: not logged in. Run: aws login --profile $AWS_PROFILE  (then source this file again)" >&2
  return 1
}
REGISTRY="$ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"
NAME="orders-byhand"
none() { [ "$1" = "None" ] && echo "" || echo "$1"; }

# The image: the newest one in ECR (published from main by your CI)
IMAGE_TAG="$(none "$(aws ecr describe-images --repository-name aws-devops-platform \
  --query 'sort_by(imageDetails,&imagePushedAt)[-1].imageTags[0]' --output text 2>/dev/null)")"
IMAGE="${IMAGE_TAG:+$REGISTRY/aws-devops-platform:$IMAGE_TAG}"

# The network (from 0.5's vpc-up.sh, run with VPC_NAME=orders-byhand-vpc)
VPC_ID="$(none "$(aws ec2 describe-vpcs --filters Name=tag:Name,Values=$NAME-vpc --query 'Vpcs[0].VpcId' --output text)")"
PUBLIC_SUBNET_A=""; PUBLIC_SUBNET_B=""; ALB_SG=""; APP_SG=""
if [ -n "$VPC_ID" ]; then
  PUBLIC_SUBNET_A="$(none "$(aws ec2 describe-subnets --filters Name=vpc-id,Values=$VPC_ID Name=tag:Name,Values=$NAME-vpc-public-a --query 'Subnets[0].SubnetId' --output text)")"
  PUBLIC_SUBNET_B="$(none "$(aws ec2 describe-subnets --filters Name=vpc-id,Values=$VPC_ID Name=tag:Name,Values=$NAME-vpc-public-b --query 'Subnets[0].SubnetId' --output text)")"
  ALB_SG="$(none "$(aws ec2 describe-security-groups --filters Name=vpc-id,Values=$VPC_ID Name=group-name,Values=$NAME-alb-sg --query 'SecurityGroups[0].GroupId' --output text)")"
  APP_SG="$(none "$(aws ec2 describe-security-groups --filters Name=vpc-id,Values=$VPC_ID Name=group-name,Values=$NAME-app-sg --query 'SecurityGroups[0].GroupId' --output text)")"
fi

# The load balancer and target group, if they exist
ALB_ARN="$(none "$(aws elbv2 describe-load-balancers --names $NAME-alb --query 'LoadBalancers[0].LoadBalancerArn' --output text 2>/dev/null)")"
ALB_DNS="$(none "$(aws elbv2 describe-load-balancers --names $NAME-alb --query 'LoadBalancers[0].DNSName' --output text 2>/dev/null)")"
TG_ARN="$(none "$(aws elbv2 describe-target-groups --names $NAME-tg --query 'TargetGroups[0].TargetGroupArn' --output text 2>/dev/null)")"

export ACCOUNT_ID REGISTRY NAME IMAGE_TAG IMAGE VPC_ID PUBLIC_SUBNET_A PUBLIC_SUBNET_B ALB_SG APP_SG ALB_ARN ALB_DNS TG_ARN
echo "p2-env: region=$AWS_REGION image=${IMAGE_TAG:-<none in ECR!>} vpc=${VPC_ID:-<none>} alb=${ALB_DNS:-<none>}" >&2
