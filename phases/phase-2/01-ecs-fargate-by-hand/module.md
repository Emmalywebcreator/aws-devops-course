---
phase: "phase-2"
moduleId: "2.1"
title: "ECS on Fargate by hand"
goal: "Run orders-api on ECS Fargate behind a load balancer using only the CLI, explain task versus service, and tear everything down in the same session."
timeEstimate: "5-7h"
costEstimate: "<$1"
costAssumptions: "us-east-1, on-demand, no free tier; AWS price list checked 2026-12-13 (see §4): Fargate USD 0.04048/vCPU-h + 0.004445/GB-h (0.25 vCPU + 0.5 GB ≈ 0.0123/h), ALB USD 0.0225/h + 0.008/LCU-h, public IPv4 0.005/h each; one ~3 h session ≈ $0.17; if you skip teardown ≈ $1.20/day"
lastVerified: null
prerequisites: ["1.6"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "awscli": "2.33.14"
  "fargatePlatformVersion": "1.4.0"
---

# Phase 2 · Module 2.1 — ECS on Fargate by hand

## 1. Goal

Run orders-api on ECS Fargate behind a load balancer using only the CLI, explain task versus service, and tear everything down in the same session.

## 2. Prerequisites

- **Modules:** you passed the [Phase 1 gate (1.6)](../../phase-1/06-phase-1-gate/module.md): ECR holds images built from `main`, each reporting its own `sha-…` at `/version`. Also used directly:
  - [0.5 AWS core mental model + CLI](../../phase-0/05-aws-core-cli/module.md): VPCs, subnets, security groups, IAM roles, and its reference `vpc-up.sh` / `vpc-down.sh` (this module runs them in "no-NAT" mode).
  - [0.2 Networking fundamentals](../../phase-0/02-networking/module.md): ports, "timeout vs refused", HTTP status codes.
  - [1.2 Containers](../../phase-1/02-containers/module.md): images, ports, healthchecks, `0.0.0.0`.
  - [0.6 Capstone](../../phase-0/06-capstone/module.md): `orders-api` on one EC2 instance, the starting point this module improves on.
- **Tools installed:** AWS CLI 2.33.14 with your `aws login` session (0.0), `curl`.
- **Access:** your AWS account (admin user).
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

> **One sitting.** Everything this module creates bills by the hour, and **nothing is kept**. Plan one session of 3–4 hours for Labs 1–4 and the debugging lab, and run the teardown (section 9) at the end of it, even if you didn't finish. Starting again later is cheap: re-running the labs takes about 30 minutes.

## 3. Time estimate

**5–7 hours**, of which about 3–4 hours have resources running.

| Lab | Time |
|---|---|
| 1 — The pieces: network, logs, role, cluster, task definition | 1–1.5 h |
| 2 — A task, on its own | 0.5–1 h |
| 3 — A service behind a load balancer | 1–1.5 h |
| 4 — Self-healing and scaling | 0.5 h |
| Debugging lab | 0.5–1 h |
| Teardown and confirmation (section 9) | 0.5 h |
| Reading the concepts | 1 h |

## 4. Cost estimate

**Under USD 1** (about USD 0.17) if you tear down at the end of the session. Prices are on-demand list prices for `us-east-1` from AWS's price list, **checked 2026-12-13** (pricing pages: https://aws.amazon.com/fargate/pricing/, https://aws.amazon.com/elasticloadbalancing/pricing/, https://aws.amazon.com/vpc/pricing/).

| Resource | Billed while idle? | Unit price (assumption) | Expected use in one session | Cost |
|---|---|---|---|---|
| Fargate task, 0.25 vCPU + 0.5 GB (Linux/x86) | **yes, every second it runs** (1-minute minimum) | USD 0.04048 per vCPU-hour + USD 0.004445 per GB-hour → 0.25 × 0.04048 + 0.5 × 0.004445 = **USD 0.0123/hour** | ≈ 3.5 task-hours (Lab 2's task, the service, Lab 4's second task) | ≈ USD 0.04 |
| Application Load Balancer | **yes, every hour or part-hour** | USD 0.0225/hour | ≈ 3 hours | ≈ USD 0.07 |
| ALB capacity units (LCU: AWS's unit for how much traffic the load balancer handled) | per use | USD 0.008 per LCU-hour | a few hundred test requests: well under 1 LCU-hour | < USD 0.01 |
| Public IPv4 addresses (one per ALB subnet, one per task) | **yes, every hour** | USD 0.005/hour each (0.5) | ALB 2 × 3 h + tasks ≈ 3.5 h ≈ 9.5 address-hours | ≈ USD 0.05 |
| CloudWatch Logs | per GB ingested and stored | USD 0.50/GB ingested, USD 0.03/GB-month stored (author's figures, **re-check**: https://aws.amazon.com/cloudwatch/pricing/) | a few KB; kept 1 day | < USD 0.01 |
| Image pull, ECR → Fargate in the same Region | no | no charge for data transfer within one Region between ECR and Fargate (https://aws.amazon.com/ecr/pricing/) | one ≈ 0.1 GB pull per task start | USD 0 |
| Data out to you (`curl` responses) | per GB | EC2 data-out rates | a few KB | ≈ USD 0 |
| ECR storage | per GB-month | as in 1.5: the Phase 1 repository, kept; this module stores nothing new | — | (already counted in 1.5) |
| VPC, subnets, security groups, cluster, task definitions, IAM role | no | no charge | — | USD 0 |
| NAT Gateway | — | **not used**: tasks get public IPs, protected by security groups (no-NAT design, 0.5) | — | USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand; no free tier assumed; Fargate Linux/x86; one session of about 3 hours.
- **Total if you follow the teardown steps:** under USD 1 (the table adds to about USD 0.17).
- **If you skip teardown: about USD 1.20/day** (≈ USD 36/month) with the service at 1 task: ALB 0.0225 × 24 = **0.54**; task 0.0123 × 24 = **0.30**; 3 public IPv4 addresses (2 ALB + 1 task) × 0.005 × 24 = **0.36**; LCU and logs ≈ 0. Sum ≈ **1.20**. Scaling the service to 0 saves only the task and its address (0.30 + 0.12 = 0.42): about **USD 0.78/day still bills** (ALB 0.54 + its two addresses 0.24). **The load balancer bills whether or not anything is behind it.**

## 5. Concepts

> Each concept is short and used straight away in a lab.

### Fargate and ECS: containers without servers to manage

- **Problem it solves:** in 0.6 you ran `orders-api` on one EC2 instance, started by user data. If it crashed, it stayed crashed. Running containers for real means a place to run them, restarting them when they die, and replacing them without downtime, for many containers.
- **How it works:** **ECS** (Elastic Container Service) is AWS's container *orchestrator*: a service that decides where your containers run, starts them, and restarts them when they stop. You describe *what* should run, and it keeps it running. **Fargate** is the way of running ECS containers where AWS provides the machine: you ask for CPU and memory per task, and never see, patch or pay for a server. Four words, each a step up:
  - a **cluster** is a named group to run things in (on Fargate, just a name: there are no servers in it);
  - a **task definition** is the recipe: which image, how much CPU and memory, which port, which environment variables, where logs go. Each change makes a new **revision** (`orders-byhand:1`, `:2`, …);
  - a **task** is one running copy of a task definition: one or more containers, with its own network interface and IP address (**`awsvpc`** networking);
  - a **service** keeps a chosen number of tasks running (**desired count**): if one stops, it starts a replacement, and it can register tasks with a load balancer.
- **Applied in:** Labs 1–4.
- **Source:** https://docs.aws.amazon.com/AmazonECS/latest/developerguide/Welcome.html · task vs service: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/ecs_services.html · Fargate platform versions: https://docs.aws.amazon.com/AmazonECS/latest/developerguide/platform-fargate.html

### Task versus service: the one distinction that matters most

- **Problem it solves:** "I started it and it's gone" is the most common first ECS surprise.
- **How it works:** a **task** started on its own (`run-task`) runs until it exits or is stopped, and then it's gone: nothing brings it back. A **service** owns its tasks: it compares *desired* with *running* every few seconds and starts or stops tasks to match. Worked example, Labs 2 and 4 side by side:

  ```text
  run-task, then stop-task:          RUNNING → STOPPED                                  (and that's the end)
  service desired=1, stop its task:  RUNNING → STOPPED → a NEW task PROVISIONING → RUNNING  (within a minute)
  ```

  Rule of thumb: **one-off jobs are tasks; anything that should stay up is a service.**
- **Applied in:** Labs 2 and 4.

### Two IAM roles for a task

- **Problem it solves:** before your container even starts, *something* must pull the image from your private ECR repository and send its logs to CloudWatch. That something needs permissions.
- **How it works:** a task can have two roles (0.5: roles, not keys):
  - the **task execution role** is used by ECS itself, *around* your container: pulling the image, writing logs. AWS publishes a managed policy with exactly that, `AmazonECSTaskExecutionRolePolicy`.
  - the **task role** is used by *your code inside* the container to call AWS. `orders-api` calls nothing in AWS, so it needs none (yet).

  Both are trusted by the service principal **`ecs-tasks.amazonaws.com`**.
- **Applied in:** Lab 1.
- **Source:** https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task_execution_IAM_role.html

### The load balancer: one stable address in front of moving tasks

- **Problem it solves:** every task gets a new IP address. When the service replaces a task, the address changes. Clients can't chase that, and with two tasks, which one do they call?
- **How it works:** an **Application Load Balancer (ALB)** has one stable DNS name. Its pieces:
  - a **listener** waits for connections (here, HTTP on port 80) and forwards them to…
  - a **target group**: the list of tasks (**targets**, by IP, port 8000) that can serve. The target group **health-checks** every target (`GET /health` every 30 s by default) and only sends traffic to **healthy** ones.
  - The ECS service **registers** each new task in the target group and deregisters stopped ones, so the list is always current. And if the target group marks a task **unhealthy** for long enough, the service stops it and starts a new one. The **health check grace period** (Lab 3) gives a new task time to start before that can happen.

  It lives in **two subnets in two availability zones** (ALBs require at least two), so it survives one zone failing.
- **Applied in:** Lab 3 and the debugging lab.
- **Source:** https://docs.aws.amazon.com/elasticloadbalancing/latest/application/introduction.html · health checks: https://docs.aws.amazon.com/elasticloadbalancing/latest/application/target-group-health-checks.html · ECS with an ALB (two AZs, `ip` targets for `awsvpc`): https://docs.aws.amazon.com/AmazonECS/latest/developerguide/alb.html

### Security groups that point at each other

- **Problem it solves:** the tasks have public IP addresses (no NAT, 0.5), so their security group is the only thing stopping the whole internet from calling port 8000 directly.
- **How it works:** a security group rule can allow traffic **from another security group** instead of from an IP range. Two groups:
  - `orders-byhand-alb-sg`: allows TCP 80 from `0.0.0.0/0` (the world may call the load balancer);
  - `orders-byhand-app-sg`: allows TCP 8000 **only from `orders-byhand-alb-sg`** (only the load balancer may call the tasks).

  The tasks need no inbound rule for anyone else, and their public IP is used only to go *out* (to pull the image from ECR).
- **Applied in:** Labs 1–3 and the debugging lab.
- **Source:** https://docs.aws.amazon.com/vpc/latest/userguide/security-group-rules.html

## 6. Labs

> **Region:** `us-east-1` for every lab.
>
> **Names and tags:** everything this module creates is named `orders-byhand…` and tagged `course=aws-devops-platform`, `phase=2`. Teardown and the confirmation rely on that.
>
> **Every new terminal (all labs):**
>
> ```bash
> export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
> aws login --profile p0-admin           # if your session has expired
> source ~/aws-devops-course/phases/phase-2/01-ecs-fargate-by-hand/labs/p2-env.sh
> ```
>
> `p2-env.sh` (read it first: it only *reads*) finds everything by name and sets `$IMAGE` (the newest image in ECR), `$VPC_ID`, `$PUBLIC_SUBNET_A`, `$PUBLIC_SUBNET_B`, `$ALB_SG`, `$APP_SG`, `$ALB_ARN`, `$ALB_DNS` and `$TG_ARN`, so a new terminal loses nothing.
>
> **If you stop in the middle:** run section 9's teardown. Everything here bills by the hour.

### Lab 1 — The pieces: network, logs, role, cluster, task definition

- **Region:** `us-east-1`.
- **Task:** build everything a task needs, none of which costs anything by itself: a public-only VPC, two security groups, a log group, the task execution role, a cluster, and a task definition.

**1. Check the image exists** (from 1.6). `p2-env.sh` printed it; check it's a `sha-…` tag:

```bash
echo "$IMAGE"            # <account-id>.dkr.ecr.us-east-1.amazonaws.com/aws-devops-platform:sha-<12 characters>
```

If it says `<none in ECR!>`, push one first: merge any change to `main` (1.5's `publish` job), then source `p2-env.sh` again.

**2. The network: 0.5's reference `vpc-up.sh` in no-NAT mode**, under its own name, tagged for Phase 2:

```bash
VPC_NAME=orders-byhand-vpc VPC_CIDR=10.20.0.0/16 COURSE_PHASE=2 \
  bash "$P0_SOLUTIONS/vpc-up.sh" --public-only
```

`--public-only` builds two public subnets in two AZs and **no** private subnet: nothing will ever need a NAT gateway. (`vpc-up.sh` also makes an empty security group `orders-byhand-vpc-sg`; this module doesn't use it, and `vpc-down.sh` removes it.)

**3. Two security groups that point at each other:**

```bash
source "$LABS/p2-env.sh"          # picks up the new VPC and subnets
TAGS='{Key=course,Value=aws-devops-platform},{Key=phase,Value=2}'

ALB_SG="$(aws ec2 create-security-group --group-name orders-byhand-alb-sg --description "orders-byhand ALB: HTTP from anywhere" \
  --vpc-id "$VPC_ID" --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=orders-byhand-alb-sg},$TAGS]" \
  --query GroupId --output text)"
APP_SG="$(aws ec2 create-security-group --group-name orders-byhand-app-sg --description "orders-byhand tasks: 8000 from the ALB only" \
  --vpc-id "$VPC_ID" --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=orders-byhand-app-sg},$TAGS]" \
  --query GroupId --output text)"

aws ec2 authorize-security-group-ingress --group-id "$ALB_SG" --protocol tcp --port 80 --cidr 0.0.0.0/0 >/dev/null
aws ec2 authorize-security-group-ingress --group-id "$APP_SG" \
  --ip-permissions "IpProtocol=tcp,FromPort=8000,ToPort=8000,UserIdGroupPairs=[{GroupId=$ALB_SG}]" >/dev/null
```

The last line is the "from another security group" rule: `UserIdGroupPairs` names the *group* allowed in, instead of a CIDR.

**4. Logs, kept for one day:**

```bash
aws logs create-log-group --log-group-name /ecs/orders-byhand --tags course=aws-devops-platform,phase=2
aws logs put-retention-policy --log-group-name /ecs/orders-byhand --retention-in-days 1
```

**5. The task execution role** (trusted by ECS tasks, with AWS's managed policy for pulling images and writing logs):

```bash
cat > /tmp/ecs-tasks-trust.json <<'EOF'
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"ecs-tasks.amazonaws.com"},"Action":"sts:AssumeRole"}]}
EOF
aws iam create-role --role-name orders-byhand-task-exec --assume-role-policy-document file:///tmp/ecs-tasks-trust.json \
  --tags Key=course,Value=aws-devops-platform Key=phase,Value=2 >/dev/null
aws iam attach-role-policy --role-name orders-byhand-task-exec \
  --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy
rm /tmp/ecs-tasks-trust.json
```

**6. The cluster and the task definition:**

```bash
aws ecs create-cluster --cluster-name orders-byhand \
  --tags key=course,value=aws-devops-platform key=phase,value=2 >/dev/null

cat > /tmp/orders-byhand-task.json <<EOF
{
  "family": "orders-byhand",
  "networkMode": "awsvpc",
  "requiresCompatibilities": ["FARGATE"],
  "cpu": "256",
  "memory": "512",
  "executionRoleArn": "arn:aws:iam::${ACCOUNT_ID}:role/orders-byhand-task-exec",
  "containerDefinitions": [{
    "name": "orders-api",
    "image": "${IMAGE}",
    "essential": true,
    "portMappings": [{ "containerPort": 8000, "protocol": "tcp" }],
    "logConfiguration": {
      "logDriver": "awslogs",
      "options": {
        "awslogs-group": "/ecs/orders-byhand",
        "awslogs-region": "${AWS_REGION}",
        "awslogs-stream-prefix": "app"
      }
    }
  }],
  "tags": [{ "key": "course", "value": "aws-devops-platform" }, { "key": "phase", "value": "2" }]
}
EOF
grep -c 'sha-' /tmp/orders-byhand-task.json        # 1: your real image tag made it in
aws ecs register-task-definition --cli-input-json file:///tmp/orders-byhand-task.json \
  --query 'taskDefinition.[family,revision,status]' --output text
rm /tmp/orders-byhand-task.json
```

Reading the task definition:
- `cpu: "256"` is a quarter of a vCPU and `memory: "512"` is MB: the smallest Fargate size.
- The heredoc has **no quotes** around `EOF`, so the shell fills in `${ACCOUNT_ID}`, `${IMAGE}` and `${AWS_REGION}` (0.5).
- There's no `APP_VERSION` here: the image already carries it (1.6).
- ECS tags use lowercase `key`/`value`, unlike EC2's `Key`/`Value`.

- **Expected result:** `vpc-up.sh` prints `VPC_ID=…`, `PUBLIC_SUBNET_A=…`, `PUBLIC_SUBNET_B=…` and an empty `PRIVATE_SUBNET_A=`. `register-task-definition` prints `orders-byhand  1  ACTIVE`.
- **Verification command:**

```bash
source "$LABS/p2-env.sh"
aws ec2 describe-security-groups --group-ids "$APP_SG" \
  --query 'SecurityGroups[0].IpPermissions[0].UserIdGroupPairs[0].GroupId' --output text        # expect: the same ID as $ALB_SG
echo "$ALB_SG"
aws ecs describe-task-definition --task-definition orders-byhand \
  --query 'taskDefinition.containerDefinitions[0].image' --output text                          # expect: $IMAGE
aws iam list-attached-role-policies --role-name orders-byhand-task-exec --query 'AttachedPolicies[].PolicyName' --output text   # expect: AmazonECSTaskExecutionRolePolicy
```

- **Teardown command:** if you stop here, run section 9 (nothing in Lab 1 bills, but leave nothing behind).
- **Cost note:** USD 0: none of these bill by themselves.

### Lab 2 — A task, on its own

- **Region:** `us-east-1`.
- **Task:** start one task with `run-task`, reach it directly, stop it, and watch nothing bring it back.

```bash
source "$LABS/p2-env.sh"
TASK_ARN="$(aws ecs run-task --cluster orders-byhand --task-definition orders-byhand \
  --launch-type FARGATE --platform-version 1.4.0 \
  --network-configuration "awsvpcConfiguration={subnets=[$PUBLIC_SUBNET_A],securityGroups=[$APP_SG],assignPublicIp=ENABLED}" \
  --query 'tasks[0].taskArn' --output text)"
echo "$TASK_ARN"
aws ecs wait tasks-running --cluster orders-byhand --tasks "$TASK_ARN"       # 30–90 s: pulling the image
aws ecs describe-tasks --cluster orders-byhand --tasks "$TASK_ARN" --query 'tasks[0].[lastStatus,platformVersion]' --output text
```

`--platform-version 1.4.0` pins the Fargate platform (the environment AWS runs your task in), the same habit as pinning everything else. `assignPublicIp=ENABLED` gives the task a public address, which it needs to reach ECR without a NAT gateway.

**Reach it directly.** The task's security group only lets the load balancer in, and there's no load balancer yet. Open port 8000 to *your* address only, briefly. Each task gets its own network interface (an **ENI**, *elastic network interface*: a virtual network card); the first two lines find it and its public IP:

```bash
ENI="$(aws ecs describe-tasks --cluster orders-byhand --tasks "$TASK_ARN" \
  --query "tasks[0].attachments[0].details[?name=='networkInterfaceId'].value" --output text)"
TASK_IP="$(aws ec2 describe-network-interfaces --network-interface-ids "$ENI" --query 'NetworkInterfaces[0].Association.PublicIp' --output text)"
MY_IP="$(curl -4 -s https://checkip.amazonaws.com | tr -d '[:space:]')"
aws ec2 authorize-security-group-ingress --group-id "$APP_SG" --protocol tcp --port 8000 --cidr "$MY_IP/32" >/dev/null
curl -s --retry 10 --retry-all-errors --retry-delay 2 "http://$TASK_IP:8000/version"; echo
aws ec2 revoke-security-group-ingress --group-id "$APP_SG" --protocol tcp --port 8000 --cidr "$MY_IP/32" >/dev/null
aws logs tail /ecs/orders-byhand --since 10m | tail -3
```

**Stop it, and wait:**

```bash
aws ecs stop-task --cluster orders-byhand --task "$TASK_ARN" --reason "Lab 2: a task on its own" >/dev/null
aws ecs wait tasks-stopped --cluster orders-byhand --tasks "$TASK_ARN"
sleep 60
aws ecs list-tasks --cluster orders-byhand --desired-status RUNNING --query 'length(taskArns)'
```

- **Expected result:** `RUNNING  1.4.0`. `/version` prints `{"version":"sha-…"}`: the same tag as `$IMAGE`. The log tail shows uvicorn's startup lines and your `GET /version` request. After `stop-task`, a minute later the cluster has **`0`** running tasks: nothing replaced it.
- **Verification command:**

```bash
aws ecs describe-tasks --cluster orders-byhand --tasks "$TASK_ARN" --query 'tasks[0].[lastStatus,stoppedReason]' --output text   # expect: STOPPED  Lab 2: a task on its own
aws ec2 describe-security-groups --group-ids "$APP_SG" --query 'length(SecurityGroups[0].IpPermissions[0].IpRanges)'          # expect: 0 (your /32 is gone again)
```

- **Teardown command:** the task is stopped (no more cost). If you stop here, run section 9.
- **Cost note:** about USD 0.01 for the task's few minutes, plus its public address.

### Lab 3 — A service behind a load balancer

- **Region:** `us-east-1`.
- **Task:** create the target group, the load balancer and its listener, then a service that keeps one task running and registered. Reach the app through the load balancer's DNS name. **Billing for the load balancer starts here.**

**1. Target group and load balancer:**

```bash
source "$LABS/p2-env.sh"
TG_ARN="$(aws elbv2 create-target-group --name orders-byhand-tg --protocol HTTP --port 8000 \
  --vpc-id "$VPC_ID" --target-type ip --health-check-path /health \
  --tags Key=course,Value=aws-devops-platform Key=phase,Value=2 \
  --query 'TargetGroups[0].TargetGroupArn' --output text)"

ALB_ARN="$(aws elbv2 create-load-balancer --name orders-byhand-alb --type application --scheme internet-facing \
  --subnets "$PUBLIC_SUBNET_A" "$PUBLIC_SUBNET_B" --security-groups "$ALB_SG" \
  --tags Key=course,Value=aws-devops-platform Key=phase,Value=2 \
  --query 'LoadBalancers[0].LoadBalancerArn' --output text)"
aws elbv2 wait load-balancer-available --load-balancer-arns "$ALB_ARN"       # 2–4 minutes

aws elbv2 create-listener --load-balancer-arn "$ALB_ARN" --protocol HTTP --port 80 \
  --default-actions "Type=forward,TargetGroupArn=$TG_ARN" >/dev/null
```

`--target-type ip` is required for Fargate: targets are task IP addresses, not instances.

**2. The service:**

```bash
aws ecs create-service --cluster orders-byhand --service-name orders-api \
  --task-definition orders-byhand --desired-count 1 \
  --launch-type FARGATE --platform-version 1.4.0 \
  --network-configuration "awsvpcConfiguration={subnets=[$PUBLIC_SUBNET_A,$PUBLIC_SUBNET_B],securityGroups=[$APP_SG],assignPublicIp=ENABLED}" \
  --load-balancers "targetGroupArn=$TG_ARN,containerName=orders-api,containerPort=8000" \
  --health-check-grace-period-seconds 60 \
  --tags key=course,value=aws-devops-platform key=phase,value=2 >/dev/null
aws ecs wait services-stable --cluster orders-byhand --services orders-api       # 2–5 minutes
```

`--load-balancers` tells the service which target group to register its tasks in, and which container and port receive the traffic. `--health-check-grace-period-seconds 60` gives a new task a minute to start before failed health checks count against it.

**3. Through the front door:**

```bash
source "$LABS/p2-env.sh"           # picks up $ALB_DNS
aws elbv2 describe-target-health --target-group-arn "$TG_ARN" \
  --query 'TargetHealthDescriptions[].[Target.Id,TargetHealth.State]' --output text
curl -s "http://$ALB_DNS/health"; echo
curl -s "http://$ALB_DNS/version"; echo
curl -s -X POST "http://$ALB_DNS/orders" -H 'content-type: application/json' -d '{"item":"coffee"}'; echo
```

- **Expected result:** `services-stable` returns (the service has 1 running task, registered and healthy). The target group lists one target, a private IP like `10.20.x.y`, `healthy`. Through the ALB: `{"status":"ok"}`, `{"version":"sha-…"}` (your image's tag), and the new order, `{"item":"coffee","quantity":1,"id":1}`.
- **Verification command:**

```bash
aws ecs describe-services --cluster orders-byhand --services orders-api \
  --query 'services[0].[status,desiredCount,runningCount]' --output text          # expect: ACTIVE  1  1
curl -s -o /dev/null -w '%{http_code}\n' "http://$ALB_DNS/health"                  # expect: 200
```

- **Teardown command:** if you stop here, **run section 9 now**: the load balancer and the task bill every hour (≈ USD 1.20/day together).
- **Cost note:** from here until teardown, ≈ USD 0.05/hour (ALB 0.0225 + task 0.0123 + 3 public addresses 0.015).

### Lab 4 — Self-healing and scaling

- **Region:** `us-east-1`.
- **Task:** stop the service's task and watch it come back; scale to 2 and to 0; see what each costs.

**1. Kill the task.** Compare with Lab 2:

```bash
source "$LABS/p2-env.sh"
OLD="$(aws ecs list-tasks --cluster orders-byhand --service-name orders-api --query 'taskArns[0]' --output text)"
aws ecs stop-task --cluster orders-byhand --task "$OLD" --reason "Lab 4: does the service notice?" >/dev/null
for i in $(seq 1 12); do
  aws ecs list-tasks --cluster orders-byhand --service-name orders-api --desired-status RUNNING --query 'taskArns' --output text | tr '\t' '\n'
  echo "--- $((i*10)) s"; sleep 10
done
aws ecs describe-services --cluster orders-byhand --services orders-api --query 'services[0].events[0:4].message' --output text
```

**2. Scale to 2, then to 0:**

```bash
aws ecs update-service --cluster orders-byhand --service orders-api --desired-count 2 >/dev/null
aws ecs wait services-stable --cluster orders-byhand --services orders-api
aws elbv2 describe-target-health --target-group-arn "$TG_ARN" --query 'TargetHealthDescriptions[].TargetHealth.State' --output text

aws ecs update-service --cluster orders-byhand --service orders-api --desired-count 0 >/dev/null
aws ecs wait services-stable --cluster orders-byhand --services orders-api
curl -s -o /dev/null -w '%{http_code}\n' "http://$ALB_DNS/health"

aws ecs update-service --cluster orders-byhand --service orders-api --desired-count 1 >/dev/null
aws ecs wait services-stable --cluster orders-byhand --services orders-api
```

- **Expected result:**
  - After `stop-task`, a **different** task ARN appears within about a minute, and the service events say it `has started 1 tasks` and registered it in the target group. That's the service doing its job.
  - At 2: two `healthy` targets.
  - At 0: the ALB answers **`503`** (Service Unavailable): it's up, with nothing registered behind it. It still bills. (Source: https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-troubleshooting.html)
  - Back at 1 for the debugging lab.
- **Verification command:**

```bash
aws ecs describe-services --cluster orders-byhand --services orders-api --query 'services[0].[desiredCount,runningCount]' --output text   # expect: 1  1
curl -s -o /dev/null -w '%{http_code}\n' "http://$ALB_DNS/health"                                                                      # expect: 200
```

- **Teardown command:** continue to the debugging lab, then section 9. If you're stopping, **section 9 now**.
- **Cost note:** the second task adds ≈ USD 0.017/hour (task + its address) while it runs.

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** a teammate "tightened security" on the app's security group. The tasks are running, the service says nothing is wrong at first, but the site no longer answers.
- **How to create the broken state:** with the service at 1 healthy task (end of Lab 4):

```bash
bash "$LABS/debug-unhealthy/break.sh"
```

- **Symptom you will see:** after 1–2 minutes,

```bash
curl -s -o /dev/null -w '%{http_code}\n' -m 30 "http://$ALB_DNS/health"
# 504 or 503 (the exact code depends on timing; it isn't 200)
```

  and soon the service starts replacing tasks over and over.
- **Your task:**
  1. Ask the target group *why* it isn't sending traffic: `aws elbv2 describe-target-health --target-group-arn "$TG_ARN"`. Read the `State`, `Reason` and `Description`.
  2. A health check that **times out** (0.2: dropped packets, not refused) points at a firewall. Which security group sits in front of the tasks, and what does it allow? (`aws ec2 describe-security-groups --group-ids "$APP_SG"`.)
  3. Read the service's recent events (`aws ecs describe-services … --query 'services[0].events[0:5].message'`). Why is it stopping healthy-looking tasks?
  4. Fix it with **one** command, and write one sentence: what was wrong and which output proved it.
- **Done when:**

```bash
aws ecs wait services-stable --cluster orders-byhand --services orders-api
aws elbv2 describe-target-health --target-group-arn "$TG_ARN" --query 'TargetHealthDescriptions[].TargetHealth.State' --output text   # expect: healthy
curl -s -o /dev/null -w '%{http_code}\n' "http://$ALB_DNS/health"                                                                      # expect: 200
```

- **Teardown:** section 9 (the whole module comes down together).

The diagnosis and model explanation are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. What's the difference between a task definition, a task and a service? Which one would you use for a nightly database cleanup job, and which for `orders-api`?
2. In Lab 2 the stopped task never came back; in Lab 4 it did. Explain exactly what made the difference.
3. What does the task execution role do, and why doesn't `orders-api` need a task role yet?
4. Why must the target group's target type be `ip` for Fargate, and why does the ALB need two subnets?
5. Write the inbound rule of `orders-byhand-app-sg` in words. Why is it safer than allowing port 8000 from `0.0.0.0/0`, even though the tasks have public IPs?
6. You scale the service to 0 to save money overnight. What still bills, roughly how much per day, and what would you do instead?
7. A target shows `unhealthy` with reason `Target.Timeout`. Name two possible causes and the command that tells them apart.
8. Why does this module need **no** NAT gateway, and what would change if the tasks were in private subnets?

## 9. Teardown

**Run this at the end of every session**, finished or not. Everything in this module bills by the hour, and nothing is kept.

```bash
export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
aws login --profile p0-admin            # if needed
bash ~/aws-devops-course/phases/phase-2/01-ecs-fargate-by-hand/labs/teardown-byhand.sh
```

The script deletes in dependency order, waiting at each step (read it: it's the order you'd follow by hand):
1. the service (scaled to 0, then deleted) and any leftover task;
2. the load balancer with its listener, then the target group;
3. the task definitions, the cluster, the log group, the task execution role;
4. it waits for the load balancer's and tasks' network interfaces to be released (this can take several minutes);
5. `app-sg`, then `alb-sg` (one refers to the other);
6. the VPC, with 0.5's `vpc-down.sh`.

It ends with `done` only if every step worked. If it prints `INCOMPLETE`, wait a few minutes and run it again: it skips whatever is already gone.

**Confirm nothing is left** (each expectation is "nothing found"):

```bash
aws ecs describe-clusters --clusters orders-byhand --query 'clusters[?status==`ACTIVE`].clusterName' --output text   # expect: no output
aws elbv2 describe-load-balancers --names orders-byhand-alb 2>&1 | grep -c LoadBalancerNotFound                       # expect: 1
aws elbv2 describe-target-groups --names orders-byhand-tg 2>&1 | grep -c TargetGroupNotFound                          # expect: 1
aws ec2 describe-vpcs --filters Name=tag:Name,Values=orders-byhand-vpc --query 'Vpcs[].VpcId' --output text          # expect: no output
aws iam get-role --role-name orders-byhand-task-exec 2>&1 | grep -c NoSuchEntity                                      # expect: 1
aws logs describe-log-groups --log-group-name-prefix /ecs/orders-byhand --query 'logGroups[].logGroupName' --output text   # expect: no output
aws ecs list-task-definitions --family-prefix orders-byhand --status ACTIVE --query 'taskDefinitionArns' --output text      # expect: no output
aws ec2 describe-security-groups --filters "Name=group-name,Values=orders-byhand-*" --query 'SecurityGroups[].GroupId' --output text   # expect: no output
aws resourcegroupstaggingapi get-resources --tag-filters Key=course,Values=aws-devops-platform Key=phase,Values=2 \
  --query 'ResourceTagMappingList[].ResourceARN' --output json                                                        # expect: [] (rerun after 15 min if it lags)
```

The tag check can list task definitions for a while: the script deregisters and then deletes them, and deletion finishes in the background. They cost nothing. Anything else listed means something is still there: run the teardown script again.

**Kept on purpose:** nothing from this module. (Your ECR repository, its images and the `gha-deploy` role from Phase 1 aren't touched.)

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-13. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** AWS CLI 2.33.14 · Fargate platform version 1.4.0 · 0.5's reference `vpc-up.sh` / `vpc-down.sh` (with `COURSE_PHASE=2`).
- **Prices:** Fargate vCPU/GB-hour and ALB hour/LCU-hour from the AWS price list (`AmazonECS`, `AWSELB`, us-east-1), fetched 2026-12-13; public IPv4 from 0.5 (2026-12-12); CloudWatch Logs ingestion is the author's figure.
- **Notes (author dry run, not a verification):** against a local **mock** of AWS (moto 5.2.7, fake credentials in a scratch profile): `p2-env.sh` found every resource by name; 0.5's `vpc-up.sh --public-only` with `COURSE_PHASE=2`, both security groups (incl. the group-to-group rule), log group and retention, the role and managed policy, cluster, task definition (`orders-byhand 1 ACTIVE`), target group, load balancer, listener and service were all created with the module's exact commands; the debugging lab's `break.sh` removed the rule and the one-command fix restored it; `teardown-byhand.sh` removed everything including the VPC, and every section 9 confirmation passed. The mock **can't** run Fargate tasks (its `RunTask` fails), so Lab 2 and all running-task behaviour are unobserved. **Not run against real AWS:** all of it. Not observed: real ECS/ALB timings, the exact `504`/`503` in the debugging lab, `Target.Timeout` wording, service event text, and how long ENIs take to be released after the ALB is deleted.
