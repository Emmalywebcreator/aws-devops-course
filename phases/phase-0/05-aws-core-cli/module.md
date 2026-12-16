---
phase: "phase-0"
moduleId: "0.5"
title: "AWS core mental model + CLI"
goal: "Explain IAM, VPC, EC2 and S3 correctly and drive them from the CLI."
timeEstimate: "10-12h"
costEstimate: "<$1"
costAssumptions: "us-east-1, on-demand, no free tier assumed; prices checked 2026-12-12 against AWS price-list feeds (NAT rate from the VPC pricing page, re-confirm on the human run); NAT Gateway created, verified and deleted in the same session (target < 30 min); each instance terminated when its lab ends; if you skip teardown ≈ $1.60/day, of which the NAT Gateway alone ≈ $1.10/day"
lastVerified: null
prerequisites: ["0.0", "0.1", "0.2", "0.3"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "awscli": "2.33.14"
---

# Phase 0 · Module 0.5 — AWS core mental model + CLI

## 1. Goal

Explain IAM, VPC, EC2 and S3 correctly and drive them from the CLI.

## 2. Prerequisites

- **Modules:** [0.0 Account safety & billing guardrails](../00-account-safety/module.md) (a safe account, `aws login`), [0.1 Linux & the shell](../01-linux-shell/module.md) (shell, SSH keys), [0.2 Networking fundamentals](../02-networking/module.md) (CIDR, routing, NAT, firewalls) and [0.3 Git & GitHub workflows](../03-git-github/module.md) (why secrets must never reach Git).
- **Tools installed:** AWS CLI v2 with the `p0-admin` profile (0.0). `ssh` and `curl`.
- **Access:** your AWS account and admin user. In every terminal: `export AWS_PROFILE=p0-admin AWS_REGION=us-east-1`, and `aws login --profile p0-admin` if your session has expired.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

## 3. Time estimate

**10–12 hours.** Do the NAT lab (Lab 5) in **one sitting**: it must be created, proven and deleted in under about 30 minutes.

| Lab | Time |
|---|---|
| 1 — The VPC, by hand and then as two scripts | 3–4 h |
| 2 — EC2 in the public subnet | 1.5 h |
| 3 — S3 with encryption and a bucket policy | 1 h |
| 4 — An IAM role instead of keys | 1.5–2 h |
| 5 — NAT Gateway: create, prove, delete | 1 h |
| Debugging lab | 1 h |
| Reading the concepts | 1.5 h |

## 4. Cost estimate

**Under USD 1** if you follow the teardown steps, with the NAT lab done in one sitting. Prices are on-demand list prices for `us-east-1`, **checked 2026-12-12** against AWS's price-list feeds (the NAT gateway rate from the VPC pricing page; re-confirm it on the human run). Pricing pages: https://aws.amazon.com/ec2/pricing/on-demand/, https://aws.amazon.com/vpc/pricing/, https://aws.amazon.com/s3/pricing/.

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| NAT Gateway | **yes, every hour it exists** | USD 0.045/h + USD 0.045/GB processed | under 1 h (Lab 5) | ≈ USD 0.05 |
| Public IPv4 address (the NAT's Elastic IP, and each instance's public address) | **yes, every hour** | USD 0.005/h each | 3 addresses (Lab 2 instance, NAT, debug instance), ≤ 4 h each: 3 × 4 × 0.005 | ≈ USD 0.06 |
| EC2 `t3.micro` (Linux, on-demand) | while it exists | USD 0.0104/h | 3 instances (Lab 2, Lab 5, debug), ≤ 4 h each: 3 × 4 × 0.0104 | ≈ USD 0.12 |
| EBS 8 GiB gp3 root volume per instance | while it exists | USD 0.08/GB-month | 3 volumes, ≤ 4 h | < USD 0.01 |
| S3 bucket + one small object | no (storage is cents) | USD 0.023/GB-month | a few KB | < USD 0.01 |
| Small extras: NAT data processing (a few MB × USD 0.045/GB), S3 requests (≈ 40, incl. Lab 5's polling), data out | per use | see the pricing pages | a few MB | < USD 0.01 |
| VPC, subnets, route tables, internet gateway, security groups, IAM roles | no | no charge | all labs | USD 0 |

- **Total if you follow the teardown steps:** under USD 1 (the table adds to about USD 0.25).
- **If you skip teardown: about USD 1.60/day.** NAT Gateway 0.045 × 24 = **1.08** (before any data); its Elastic IP 0.005 × 24 = 0.12; one instance 0.0104 × 24 = 0.25 plus its public address 0.12; its disk 8 × 0.08 / 30 = 0.02. Sum: 1.08 + 0.12 + 0.25 + 0.12 + 0.02 = **1.59**. Leave the other two instances running too and add 0.27 for the private one (instance + disk, no public address) and 0.39 for the debug one (instance + address + disk): 1.59 + 0.27 + 0.39 = **about USD 2.25/day**. The NAT Gateway is the usual surprise: it is a small box that bills every hour even when nothing uses it.
- **`t3` CPU credits:** `t3` instances start in "unlimited" mode, which can add a small charge if the CPU runs flat out for hours. Nothing in these labs does that. Source: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/burstable-performance-instances-unlimited-mode.html
- **Free tier:** not assumed. New accounts may have credits or an allowance that changes these numbers (see 0.0); this module's figures are the plain on-demand ones.

## 5. Concepts

> Each concept ends with **the command that shows it**, and is used in a lab straight away.

### Regions, availability zones and the CLI

- **Problem it solves:** resources have to live somewhere physical, and you need to say exactly *which* account, *which identity* and *which region* a command acts on.
- **How it works:** a **region** (`us-east-1`) is a geographic area; an **availability zone** (AZ, `us-east-1a`) is one or more data centres inside it, isolated from the others' failures. Most resources are **regional**: a VPC in `us-east-1` doesn't exist in `eu-west-1`. IAM is **global**. Every CLI command runs as the profile in `AWS_PROFILE`, in the region in `AWS_REGION`. This course uses `us-east-1` for every lab, wherever you live: the labs aren't sensitive to the extra distance, billing alarms and Cost Explorer live there anyway, and one region keeps every command copy-pasteable. A lab that uses another region says so, on purpose. `--query` (a JMESPath expression) picks the fields you want from the JSON, and `--output text` prints them without quotes, which is what makes the CLI scriptable.
- **The command that shows it:** `aws sts get-caller-identity` (who), `aws configure get region` and `echo $AWS_REGION` (where), `aws ec2 describe-availability-zones --query 'AvailabilityZones[].ZoneName' --output text`.
- **Applied in:** all labs.

### IAM: identities, policies, and how a request is decided

- **Problem it solves:** every AWS call has to be allowed or refused, per person, per program, per action, per resource.
- **How it works:** a few words first, each used in the labs:
  - **Identity:** who is making the request. Either a **user** (a person, with long-lived credentials) or a **role** (a set of permissions that a person, a service or a program can *assume*, meaning borrow for a while, getting short-lived credentials).
  - **Policy:** a JSON document that says what is allowed or denied.
  - **Identity policy:** a policy attached to a user or role ("what may *I* do?").
  - **Resource policy:** a policy attached to the thing being accessed, such as an S3 bucket ("who may touch *me*?").
  - **Trust policy** and **permissions policy:** the two policies every role has: *who* may assume it, and *what* it may then do.
  - **Instance profile:** the small wrapper that lets an EC2 instance assume a role.

  One worked example, labelled. This policy lets its holder read one file and nothing else:

  ```text
  {"Version": "2012-10-17",
   "Statement": [{
     "Effect":   "Allow",                                  ← Allow or Deny
     "Action":   "s3:GetObject",                           ← which API call ("read an object")
     "Resource": "arn:aws:s3:::my-bucket/hello.txt"        ← which thing, by its ARN (Amazon Resource Name)
   }]}
  ```

  (The `←` notes are labels for you, not part of the JSON.) A statement can also have a `Condition` (for example "only over TLS"); Lab 3 uses one.

  **How a request is decided** (the order that matters):
  1. Everything is denied by default (**implicit deny**).
  2. If any applicable policy says **Allow**, the request can pass.
  3. If any applicable policy says **Deny** (an **explicit deny**), the request is **refused, and nothing overrides it**.

  So: **explicit deny wins over allow; allow wins over the default deny.** Worked example: policy A allows `s3:*` on everything; policy B denies `s3:DeleteBucket`. Deleting a bucket is refused (explicit deny); listing a bucket is allowed. Source: https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic.html

  **Why roles instead of keys.** A key is a password that sits in a file, never expires, and gets copied into chats and Git (0.3). A role hands out **temporary** credentials that expire within hours and rotate by themselves. Nothing has to be stored in a file or remembered for deletion. They can still be stolen (for example by an app bug that reads them from the instance) and used elsewhere, but a stolen copy stops working when it expires. Source: https://docs.aws.amazon.com/IAM/latest/UserGuide/id_credentials_temp.html
- **The command that shows it:** `aws iam get-role --role-name <name>`, `aws iam list-role-policies --role-name <name>`, and `aws iam simulate-custom-policy` (Lab 4) to ask "would this be allowed?".
- **Applied in:** Labs 3 and 4.

### VPC: your own private network

- **Problem it solves:** you need a network of your own, with addresses you choose and rules about who can talk to what (0.2).
- **How it works:** the pieces, one line each:
  - **VPC:** a private network with an address block (here `10.0.0.0/16`).
  - **Subnet:** a slice of that block, living in one AZ.
  - **Route table:** says where traffic for each destination goes next (0.2).
  - **Internet gateway (IGW):** the VPC's door to the internet.
  - **Public subnet:** one whose route table sends `0.0.0.0/0 → igw-…`. That route, not the name, is what makes it public. A **private** subnet has no such route.
  - **NAT gateway:** sits in a *public* subnet and lets *private* instances make outbound connections (updates, APIs) while staying unreachable from outside.
  - **Security group:** a stateful allow-list on the instance's network interface (a new one allows nothing inbound). **Network ACL:** a stateless allow/deny list on the subnet (the default one allows everything).

  **Worked example: follow one packet** from a private instance at `10.0.11.25` to the internet (Lab 5 builds exactly this):
  1. The private subnet's route table says `0.0.0.0/0 → nat-…`, so the packet goes to the NAT gateway.
  2. The NAT gateway, in a public subnet, swaps the private source address for its own public address (its Elastic IP).
  3. The public subnet's route table says `0.0.0.0/0 → igw-…`, so the packet leaves through the internet gateway.
  4. The reply comes back to the NAT's public address, and the NAT hands it to `10.0.11.25`. Nobody outside can *start* a connection to `10.0.11.25`: there is no route in.

  Sources: https://docs.aws.amazon.com/vpc/latest/userguide/how-it-works.html and https://docs.aws.amazon.com/vpc/latest/userguide/vpc-nat-gateway.html
- **The command that shows it:** `aws ec2 describe-route-tables`, `aws ec2 describe-security-groups`, `aws ec2 describe-network-acls`.
- **Applied in:** Labs 1, 2 and 5, and the debugging lab.

### EC2: a server you rent by the hour

- **Problem it solves:** you need a computer with an operating system, now, and you pay only while it exists.
- **How it works:** an **AMI** is the disk image it starts from (here Amazon Linux 2023). The **instance type** (`t3.micro`) sets CPU and memory. The root disk is an **EBS volume**. A **key pair** lets you SSH in (AWS keeps the public half; you keep the private file). A running instance bills for compute. A **stopped** instance doesn't, but its EBS volume (and any Elastic IP) still does; **terminate** it to stop paying for everything (source: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-instance-lifecycle.html). **IMDSv2** protects the instance's metadata endpoint (`169.254.169.254`, where its role credentials live): requests must first fetch a session token. That blocks a common app bug where an attacker tricks the server into fetching a URL for them (called **SSRF**, server-side request forgery): the trick can fetch a URL but not do the token step, so it can't read the credentials. This course always launches with `HttpTokens=required`. **EC2 vs managed services:** with EC2 *you* patch, secure and scale the machine; managed services take most of that on in return for flexibility.
- **The command that shows it:** `aws ec2 describe-instances --query 'Reservations[].Instances[].[InstanceId,State.Name,PublicIpAddress]' --output text`.
- **Applied in:** Labs 2, 4 and 5.
- **Source:** https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-instance-metadata-service.html

### S3: object storage

- **Problem it solves:** durable storage for files of any size, reachable by name over HTTPS, with no disk to manage.
- **How it works:** a **bucket** (a globally unique name) holds **objects** (a key like `nat-proof/egress-ip.txt` plus data). There are no real folders: the `/` in a key is just a character that tools display as a folder. **Block Public Access** switches off public exposure at the bucket level (on by default for new buckets). New objects are **encrypted at rest** with S3-managed keys (SSE-S3) by default. A **bucket policy** is a resource policy: it can allow or deny requests to the bucket, for example denying any request not made over TLS.
- **The command that shows it:** `aws s3api get-public-access-block --bucket <b>`, `get-bucket-encryption`, `get-bucket-policy`, and `aws s3api head-bucket --bucket <b>` (exit code 0 = exists and yours; a 404 = not found).
- **Applied in:** Labs 3, 4 and 5.
- **Sources:** https://docs.aws.amazon.com/AmazonS3/latest/userguide/Welcome.html, Block Public Access: https://docs.aws.amazon.com/AmazonS3/latest/userguide/access-control-block-public-access.html, default encryption: https://docs.aws.amazon.com/AmazonS3/latest/userguide/default-encryption-faq.html

## 6. Labs

> **Region:** `us-east-1`. Run `export AWS_PROFILE=p0-admin AWS_REGION=us-east-1` in every new terminal.
>
> **Names and tags:** every resource this module creates carries `Name`, `course=aws-devops-platform` and `phase=0` tags, and lives under a name starting `p0-`. The teardown relies on that.
>
> **Working folder:** all labs run from `~/p0-aws-core`. Create it once: `mkdir -p ~/p0-aws-core && cd ~/p0-aws-core`. Lab files from the course are referenced as `$LABS`:
>
> ```bash
> export LABS=~/aws-devops-course/phases/phase-0/05-aws-core-cli/labs
> ```
>
> **The re-entry line.** Labs 2–5 and the debugging lab use values from earlier labs (`$BUCKET`, `$INSTANCE_ID`, `$LABS`, …). A new terminal forgets them, and an empty `$BUCKET` fails in confusing ways. So each of those labs starts with:
>
> ```bash
> source ~/aws-devops-course/phases/phase-0/05-aws-core-cli/labs/p0-env.sh
> ```
>
> `source` runs a file inside your current shell, so the variables it sets stay set. This one sets the profile, region and `$LABS`, moves you to `~/p0-aws-core`, looks up your account ID and the bucket name, and finds the Lab 2 instance (if one is running) by its `Name` tag. It only reads; it creates nothing. Read it first: it's 30 lines.

### Lab 1 — The VPC, by hand and then as two scripts

- **Region:** `us-east-1`.
- **Task:** (A) build a VPC step by step so you see every piece, (B) delete it by hand in the right order, (C) write the same thing as two **idempotent** scripts (safe to run twice: the second run changes nothing), `vpc-up.sh` and `vpc-down.sh`, which the rest of this module reuses.

**A. Build it by hand** (a throwaway VPC called `p0-hand`):

```bash
cd ~/p0-aws-core
TAGS='{Key=course,Value=aws-devops-platform},{Key=phase,Value=0}'

VPC_ID="$(aws ec2 create-vpc --cidr-block 10.50.0.0/16 \
  --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=p0-hand},$TAGS]" \
  --query Vpc.VpcId --output text)"

AZ="$(aws ec2 describe-availability-zones --query 'AvailabilityZones[0].ZoneName' --output text)"
SUBNET_ID="$(aws ec2 create-subnet --vpc-id "$VPC_ID" --cidr-block 10.50.1.0/24 --availability-zone "$AZ" \
  --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=p0-hand-public},$TAGS]" \
  --query Subnet.SubnetId --output text)"

IGW_ID="$(aws ec2 create-internet-gateway \
  --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=p0-hand-igw},$TAGS]" \
  --query InternetGateway.InternetGatewayId --output text)"
aws ec2 attach-internet-gateway --internet-gateway-id "$IGW_ID" --vpc-id "$VPC_ID"

RTB_ID="$(aws ec2 create-route-table --vpc-id "$VPC_ID" \
  --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=p0-hand-rtb},$TAGS]" \
  --query RouteTable.RouteTableId --output text)"
aws ec2 create-route --route-table-id "$RTB_ID" --destination-cidr-block 0.0.0.0/0 --gateway-id "$IGW_ID"
ASSOC_ID="$(aws ec2 associate-route-table --route-table-id "$RTB_ID" --subnet-id "$SUBNET_ID" \
  --query AssociationId --output text)"

SG_ID="$(aws ec2 create-security-group --group-name p0-hand-sg --description "p0 hand-built" --vpc-id "$VPC_ID" \
  --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=p0-hand-sg},$TAGS]" \
  --query GroupId --output text)"

# the picture: this is what makes the subnet "public"
aws ec2 describe-route-tables --route-table-ids "$RTB_ID" \
  --query 'RouteTables[0].Routes[].[DestinationCidrBlock,GatewayId]' --output text
```

Expected: two lines, `10.50.0.0/16  local` and `0.0.0.0/0  igw-…`. The first is automatic (traffic inside the VPC); the second is the line that makes the subnet public.

**B. Delete it by hand, in dependency order.** First try the *wrong* order and read the error:

```bash
aws ec2 delete-vpc --vpc-id "$VPC_ID"
# An error occurred (DependencyViolation) when calling the DeleteVpc operation: The vpc 'vpc-…' has dependencies and cannot be deleted.
```

A VPC can't go while anything lives in it. Reverse the order of building:

```bash
aws ec2 delete-security-group --group-id "$SG_ID"
aws ec2 disassociate-route-table --association-id "$ASSOC_ID"
aws ec2 delete-route-table --route-table-id "$RTB_ID"
aws ec2 delete-subnet --subnet-id "$SUBNET_ID"
aws ec2 detach-internet-gateway --internet-gateway-id "$IGW_ID" --vpc-id "$VPC_ID"
aws ec2 delete-internet-gateway --internet-gateway-id "$IGW_ID"
aws ec2 delete-vpc --vpc-id "$VPC_ID"
aws ec2 describe-vpcs --vpc-ids "$VPC_ID" 2>&1 | grep -c NotFound          # expect: 1
```

**C. Write the scripts.** Create `vpc-up.sh` and `vpc-down.sh` in `~/p0-aws-core` that meet this **contract**. Reuse the commands from A and B.

> **This is the hardest task in Phase 0.** Most people need two or three tries, and that's expected. Build `vpc-up.sh` one resource at a time: add the VPC, run it twice, check the second run creates nothing; then add the internet gateway, run it twice again; and so on. If a run fails halfway, fix the script and run it again: that's exactly the situation idempotency is for.

`vpc-up.sh`:

1. Settings from environment variables with defaults: `AWS_REGION` (`us-east-1`), `VPC_NAME` (`p0-vpc`), `VPC_CIDR` (`10.0.0.0/16`, must be a `/16`).
2. It builds: the VPC (DNS hostnames on), an internet gateway attached to it, **two public subnets in two different AZs** (`<first two numbers of VPC_CIDR>.1.0/24` and `.2.0/24`, so `10.0.1.0/24` and `10.0.2.0/24` by default, auto-assigning public IPs), **one private subnet** (`.11.0/24`), a public route table (`0.0.0.0/0 → IGW`) associated with both public subnets, a **private route table with no default route** associated with the private subnet, and a security group `$VPC_NAME-sg` with **no inbound rules**.
3. `./vpc-up.sh --public-only` skips the private subnet and private route table (a "no-NAT mode": a design that never needs a NAT gateway, kept for reuse).
4. **Every** resource is tagged `Name` (`$VPC_NAME`, or `$VPC_NAME-<part>`), `course=aws-devops-platform`, `phase=0`.
5. **Idempotent:** before creating anything, look it up by its tags; running the script twice must create nothing the second time and print the same IDs.
6. **No hard-coded IDs.** On success print `VPC_ID=…`, `IGW_ID=…`, `PUBLIC_SUBNET_A=…`, `PUBLIC_SUBNET_B=…`, `PRIVATE_SUBNET_A=…`, `PUBLIC_RTB=…`, `PRIVATE_RTB=…`, `SG_ID=…` on **stdout**, and progress messages on **stderr**.

`vpc-down.sh`:

1. Finds the VPC by its `Name` tag (and `course` tag); if it doesn't exist, says so and exits 0 (so it can be re-run).
2. **Refuses** (exit 1, with a message naming what blocks it) if instances or NAT gateways still exist in the VPC.
3. Deletes in reverse order: security groups (not the VPC's default one), route tables (not the main one; remove their associations first), subnets, the internet gateway (detach, then delete), the VPC.

Four things that trip people up: `--output text` prints the word `None` when a query finds nothing, so compare against that; `set -euo pipefail` at the top makes a failed command stop the script instead of carrying on; **but not inside `$(…)`**: a function called as `X="$(my_function)"` keeps going after a failed command, so end each `aws` call inside such a function with `|| exit 1`, and check the result isn't empty; and every lookup must filter on the **VPC ID too**, so a second VPC doesn't confuse it.

Right after deleting an instance or a NAT gateway, AWS can take a minute to release its network interface. Until then, deleting the subnet or security group fails with `DependencyViolation`. That's not a bug in your script: wait 60 seconds and run `vpc-down.sh` again (the reference version retries by itself).

Stuck? Compare with `solutions/vpc-up.sh` and `solutions/vpc-down.sh` after you've had a real try. Then run:

```bash
chmod +x vpc-up.sh vpc-down.sh
./vpc-up.sh                      # first run: creates everything, prints KEY=VALUE lines
./vpc-up.sh                      # second run: creates nothing, prints the same IDs
```

- **Expected result:** the second run prints the same `VPC_ID` as the first and no "creating …" lines.
- **Verification command:**

```bash
aws ec2 describe-vpcs --filters Name=tag:Name,Values=p0-vpc Name=tag:course,Values=aws-devops-platform --query 'length(Vpcs)'      # expect: 1
aws ec2 describe-subnets --filters Name=tag:course,Values=aws-devops-platform Name=tag:Name,Values='p0-vpc-*' --query 'length(Subnets)'   # expect: 3
aws ec2 describe-route-tables --filters Name=tag:Name,Values=p0-vpc-public-rtb --query 'RouteTables[0].Routes[].GatewayId' --output text # expect: local igw-…
./vpc-down.sh                    # deletes everything
./vpc-down.sh                    # prints "nothing to do", exits 0
aws ec2 describe-vpcs --filters Name=tag:Name,Values=p0-vpc --query 'length(Vpcs)'        # expect: 0
./vpc-up.sh --public-only | grep PRIVATE_SUBNET_A                                         # expect: PRIVATE_SUBNET_A=   (empty)
./vpc-down.sh
```

- **Teardown command:** `./vpc-down.sh` (as above). The `p0-vpc` network is rebuilt at the start of Lab 2 and stays until section 9.
- **Cost note:** USD 0. VPCs, subnets, route tables and internet gateways are free.

### Lab 2 — EC2 in the public subnet

- **Region:** `us-east-1`.
- **Task:** launch a small server in the public subnet, SSH into it, and lock its firewall to your own IP.

Every step below is safe to repeat: if you come back after tearing the instance down, run the whole block again.

```bash
source ~/aws-devops-course/phases/phase-0/05-aws-core-cli/labs/p0-env.sh
eval "$(./vpc-up.sh)"            # sets VPC_ID, PUBLIC_SUBNET_A, SG_ID, … in this terminal (see below)

# an Amazon Linux 2023 image ID for this region, from AWS's own public parameter
AMI_ID="$(aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
  --query Parameter.Value --output text)"
echo "AMI: $AMI_ID"               # write this ID down: it is part of "last verified"

# a key pair; the private half is saved to a file only you can read.
# Only if you don't already have the file: re-running create-key-pair would empty it first and lock you out.
if [ ! -s ~/.ssh/p0-core-key.pem ]; then
  aws ec2 delete-key-pair --key-name p0-core-key >/dev/null 2>&1    # a leftover key in AWS with no file is useless
  aws ec2 create-key-pair --key-name p0-core-key --key-type ed25519 --query KeyMaterial --output text > ~/.ssh/p0-core-key.pem
  chmod 600 ~/.ssh/p0-core-key.pem
fi

# the firewall: SSH (port 22) only from YOUR public address (-4 asks for the IPv4 one)
MY_IP="$(curl -4 -s https://checkip.amazonaws.com | tr -d '[:space:]')"
echo "my address: $MY_IP"        # must look like 203.0.113.7; if it is empty, check your internet connection and re-run this line
aws ec2 authorize-security-group-ingress --group-id "$SG_ID" --protocol tcp --port 22 --cidr "$MY_IP/32"
#   on a re-run this may say InvalidPermission.Duplicate: the rule is already there, which is fine

if [ -z "$INSTANCE_ID" ]; then   # p0-env.sh found no running p0-core-ec2, so launch one
  INSTANCE_ID="$(aws ec2 run-instances --image-id "$AMI_ID" --instance-type t3.micro --count 1 \
    --subnet-id "$PUBLIC_SUBNET_A" --security-group-ids "$SG_ID" --key-name p0-core-key \
    --metadata-options HttpTokens=required \
    --tag-specifications \
      'ResourceType=instance,Tags=[{Key=Name,Value=p0-core-ec2},{Key=course,Value=aws-devops-platform},{Key=phase,Value=0}]' \
      'ResourceType=volume,Tags=[{Key=Name,Value=p0-core-ec2},{Key=course,Value=aws-devops-platform},{Key=phase,Value=0}]' \
    --query 'Instances[0].InstanceId' --output text)"
fi
echo "instance: $INSTANCE_ID"
aws ec2 wait instance-status-ok --instance-ids "$INSTANCE_ID"      # waits for the 2/2 status checks (a minute or two)
PUBLIC_IP="$(aws ec2 describe-instances --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"
echo "public address: $PUBLIC_IP"

ssh -i ~/.ssh/p0-core-key.pem -o StrictHostKeyChecking=accept-new ec2-user@"$PUBLIC_IP" 'hostname; uname -r; whoami'
```

Three new pieces of shell in that block:

- `vpc-up.sh` prints lines like `VPC_ID=vpc-0abc…`. **`eval "$(./vpc-up.sh)"`** runs those lines as commands, so each one becomes a variable in your shell. Because the script is idempotent, this just *finds* the existing VPC; it creates nothing the second time.
- **SSM Parameter Store** is an AWS service that, among other things, publishes the ID of the newest Amazon Linux image under a fixed name. Asking it means you never copy an image ID from a web page.
- `if [ ! -s file ]` means "if the file doesn't exist or is empty". `if [ -z "$X" ]` means "if `$X` is empty".

The security group allows exactly one source: your `/32`. A `/32` is a block of one address (0.2). Prove the rule really is that narrow, and prove the firewall works from a **different** address using AWS CloudShell (0.0 shows how to open it; it has a different public IP from your computer). *Console UI as of 2026-11-19 (not yet re-checked): the CloudShell icon is in the top bar of the AWS Console.*

```bash
aws ec2 describe-security-groups --group-ids "$SG_ID" \
  --query 'SecurityGroups[0].IpPermissions[].IpRanges[].CidrIp' --output text       # expect: <your address>/32
# in CloudShell, with your instance's public address typed in:
timeout 5 bash -c 'echo > /dev/tcp/<PUBLIC_IP>/22' && echo REACHABLE || echo BLOCKED     # expect: BLOCKED
```

- **Expected result:** the `ssh` command prints a hostname like `ip-10-0-1-…`, a kernel version, and `ec2-user`. CloudShell prints `BLOCKED` after 5 seconds: the packets are silently dropped (a timeout, as in 0.2, not a "refused"). If your own address changes (new Wi-Fi), SSH starts timing out: re-run the `authorize-security-group-ingress` line with the new address after revoking the old one.
- **Verification command:**

```bash
aws ec2 describe-instances --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].State.Name' --output text    # expect: running
aws ec2 describe-instances --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].MetadataOptions.HttpTokens' --output text   # expect: required
ssh -i ~/.ssh/p0-core-key.pem ec2-user@"$PUBLIC_IP" 'echo reachable'                                                       # expect: reachable
```

- **Teardown command:** the instance is used again in Lab 4. If you go straight on to Lab 3 and Lab 4 now, skip this. **Whenever you stop for the day, run it**: an idle instance bills every hour. Coming back later, re-run the Lab 2 block above (it relaunches the instance and makes a new key).

```bash
source ~/aws-devops-course/phases/phase-0/05-aws-core-cli/labs/p0-env.sh
if [ -n "$INSTANCE_ID" ]; then
  aws ec2 terminate-instances --instance-ids "$INSTANCE_ID" >/dev/null
  aws ec2 wait instance-terminated --instance-ids "$INSTANCE_ID"
  ssh-keygen -R "$PUBLIC_IP" >/dev/null 2>&1      # forget this address's host key; AWS may hand it to someone else
fi
aws ec2 delete-key-pair --key-name p0-core-key
rm -f ~/.ssh/p0-core-key.pem
# confirm (expect: no output from either line)
aws ec2 describe-instances --filters Name=tag:Name,Values=p0-core-ec2 Name=instance-state-name,Values=pending,running,stopping,stopped \
  --query 'Reservations[].Instances[].InstanceId' --output text
aws ec2 describe-key-pairs --filters Name=key-name,Values=p0-core-key --query 'KeyPairs[].KeyName' --output text
```

- **Cost note:** ≈ USD 0.0154/h (instance 0.0104 + public address 0.005) plus a few cents a month for the disk. Lab 4 ends by terminating it.

### Lab 3 — S3 with encryption and a bucket policy

- **Region:** `us-east-1`.
- **Task:** create a locked-down bucket, upload a file, and add a bucket policy that refuses any request not made over TLS.

```bash
source ~/aws-devops-course/phases/phase-0/05-aws-core-cli/labs/p0-env.sh
# p0-env.sh set BUCKET="p0-core-<your account ID>-us-east-1": bucket names are global, the account ID makes it unique
echo "$BUCKET"

aws s3api create-bucket --bucket "$BUCKET" --region us-east-1      # (us-east-1 needs no LocationConstraint)
aws s3api put-bucket-tagging --bucket "$BUCKET" \
  --tagging 'TagSet=[{Key=course,Value=aws-devops-platform},{Key=phase,Value=0}]'

# 1. make "no public access" explicit, even though it is the default
aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

# 2. make the encryption setting explicit too (S3-managed keys)
aws s3api put-bucket-encryption --bucket "$BUCKET" --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

# 3. upload a file
echo "hello from p0" > hello.txt
aws s3api put-object --bucket "$BUCKET" --key hello.txt --body hello.txt

# 4. a bucket policy: DENY every request that is not over TLS (an explicit deny, which wins over any allow)
cat > bucket-policy.json <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [{
    "Sid": "DenyInsecureTransport",
    "Effect": "Deny",
    "Principal": "*",
    "Action": "s3:*",
    "Resource": ["arn:aws:s3:::$BUCKET", "arn:aws:s3:::$BUCKET/*"],
    "Condition": { "Bool": { "aws:SecureTransport": "false" } }
  }]
}
POLICY
aws s3api put-bucket-policy --bucket "$BUCKET" --policy file://bucket-policy.json
```

The `cat > file <<POLICY … POLICY` form (a **heredoc**) writes the lines between the two markers into a file. Because the first `POLICY` has **no quotes**, the shell fills in `$BUCKET` with your bucket name. In Lab 4 you'll see `<<'EOF'` **with** quotes: then the text is copied exactly, `$` signs and all. Check what was written with `grep arn bucket-policy.json`: it must show your real bucket name.

- **Expected result:** every command succeeds silently or prints a small JSON block. The CLI talks HTTPS, so your own requests still work; only a plain-HTTP request would hit the deny.
- **Verification command:**

```bash
aws s3api get-public-access-block --bucket "$BUCKET" --query 'PublicAccessBlockConfiguration.[BlockPublicAcls,BlockPublicPolicy]' --output text   # expect: True  True
aws s3api get-bucket-encryption --bucket "$BUCKET" --query 'ServerSideEncryptionConfiguration.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm' --output text   # expect: AES256
aws s3api get-bucket-policy --bucket "$BUCKET" --query Policy --output text | grep -c DenyInsecureTransport      # expect: 1
aws s3 cp "s3://$BUCKET/hello.txt" -                                                                               # expect: hello from p0
```

- **Teardown command:** the bucket is used in Labs 4 and 5, so **skip this if you're continuing**. Keeping it for a few days costs well under a cent. If you stop here for good:

```bash
source ~/aws-devops-course/phases/phase-0/05-aws-core-cli/labs/p0-env.sh
aws s3 rm "s3://$BUCKET" --recursive          # empty it first: a bucket with objects can't be deleted
aws s3api delete-bucket --bucket "$BUCKET"
aws s3api head-bucket --bucket "$BUCKET" 2>&1 | grep -c "Not Found"     # expect: 1
```

- **Cost note:** USD 0 for a few bytes.

### Lab 4 — An IAM role instead of keys

- **Region:** `us-east-1`.
- **Task:** let the Lab 2 instance read one S3 object **with no access keys on it**, then show what it still can't do.

First, **predict, then check** (this is the policy evaluation from the concepts). Two policies, an allow and a deny:

```bash
source ~/aws-devops-course/phases/phase-0/05-aws-core-cli/labs/p0-env.sh
: "${INSTANCE_ID:?no running p0-core-ec2 instance: run the Lab 2 block first}"
: "${BUCKET:?}"
#   ": ${X:?message}" stops with that message if X is empty, before anything goes wrong later
cat > allow-s3.json <<'EOF'
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":"s3:*","Resource":"*"}]}
EOF
cat > deny-delete.json <<'EOF'
{"Version":"2012-10-17","Statement":[{"Effect":"Deny","Action":"s3:DeleteBucket","Resource":"*"}]}
EOF
```

Before running anything, write down: with *both* attached to one user, is `s3:DeleteBucket` allowed? Is `s3:ListBucket`? Then ask AWS's simulator:

```bash
aws iam simulate-custom-policy --policy-input-list "$(cat allow-s3.json)" "$(cat deny-delete.json)" \
  --action-names s3:DeleteBucket s3:ListBucket --resource-arns arn:aws:s3:::example-bucket \
  --query 'EvaluationResults[].[EvalActionName,EvalDecision]' --output text
# expect: s3:DeleteBucket  explicitDeny
#         s3:ListBucket    allowed
```

`--policy-input-list` wants the policy **text** itself, one argument per policy, so `"$(cat file)"` pastes each file's contents in. (The usual `file://` shortcut doesn't work for a list of several policies here: the CLI would send the words `file://allow-s3.json` instead of the policy. Reference: https://awscli.amazonaws.com/v2/documentation/api/latest/reference/iam/simulate-custom-policy.html)

Now the role. A role needs a **trust policy** (EC2 may assume it) and a **permissions policy** (read exactly one object):

```bash
cat > trust.json <<'EOF'
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"ec2.amazonaws.com"},"Action":"sts:AssumeRole"}]}
EOF
cat > role-policy.json <<POLICY
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":"s3:GetObject","Resource":"arn:aws:s3:::$BUCKET/hello.txt"}]}
POLICY

aws iam create-role --role-name p0-ec2-s3-read --assume-role-policy-document file://trust.json \
  --tags Key=course,Value=aws-devops-platform Key=phase,Value=0
aws iam put-role-policy --role-name p0-ec2-s3-read --policy-name p0-s3-access --policy-document file://role-policy.json
aws iam create-instance-profile --instance-profile-name p0-ec2-s3-read
aws iam add-role-to-instance-profile --instance-profile-name p0-ec2-s3-read --role-name p0-ec2-s3-read
aws iam wait instance-profile-exists --instance-profile-name p0-ec2-s3-read
sleep 10                         # IAM changes can take a few seconds to be visible to EC2

# attach it to the RUNNING instance from Lab 2
aws ec2 associate-iam-instance-profile --instance-id "$INSTANCE_ID" --iam-instance-profile Name=p0-ec2-s3-read
sleep 15
```

On a re-run, `create-role` says `EntityAlreadyExists` and `associate-iam-instance-profile` says the instance already has one: both mean "already done", which is fine.

Now use it **from the instance**, over SSH. There are no keys on that machine:

```bash
SSH="ssh -i $HOME/.ssh/p0-core-key.pem ec2-user@$PUBLIC_IP"
$SSH 'ls ~/.aws 2>&1; aws configure list | grep -E "access_key|secret_key"'     # no ~/.aws folder; credentials come from "iam-role"
$SSH "aws s3 cp s3://$BUCKET/hello.txt -"                                         # the one thing the role allows
$SSH 'aws s3 ls 2>&1 | head -2'                                                   # not allowed: implicit deny
$SSH "aws s3api put-object --bucket $BUCKET --key x.txt --body /etc/hostname 2>&1 | head -2"   # not allowed either
```

And look at how the instance gets its temporary credentials: the metadata service, with IMDSv2's token step:

```bash
$SSH 'curl -s -o /dev/null -w "without token: %{http_code}\n" http://169.254.169.254/latest/meta-data/'
$SSH 'TOKEN=$(curl -s -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 60"); curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/iam/security-credentials/; echo'
```

- **Expected result:** the policy test prints `explicitDeny` for `DeleteBucket` and `allowed` for `ListBucket`. On the instance: `ls ~/.aws` says `No such file or directory`; `aws configure list` shows the credential type `iam-role`; the `cp` prints `hello from p0`; `aws s3 ls` and `put-object` fail with `AccessDenied` (the role was only allowed `GetObject` on one key). Without a token the metadata request returns `401` (IMDSv2 is enforced); with one it prints the role name `p0-ec2-s3-read`.
- **Verification command:**

```bash
aws ec2 describe-iam-instance-profile-associations --filters Name=instance-id,Values="$INSTANCE_ID" \
  --query 'IamInstanceProfileAssociations[0].State' --output text                 # expect: associated
$SSH "aws s3 cp s3://$BUCKET/hello.txt -"                                           # expect: hello from p0
```

- **Teardown command, part 1: run it now.** Lab 5 doesn't use the Lab 2 instance, so terminate it: run **Lab 2's teardown command**. Expect no output from its two confirm lines.
- **Teardown command, part 2: the role.** Lab 5 reuses the role, so **skip this if you're continuing**. If you stop here for good (order matters: a role can't be deleted while it's in a profile or has a policy):

```bash
aws iam remove-role-from-instance-profile --instance-profile-name p0-ec2-s3-read --role-name p0-ec2-s3-read
aws iam delete-instance-profile --instance-profile-name p0-ec2-s3-read
aws iam delete-role-policy --role-name p0-ec2-s3-read --policy-name p0-s3-access
aws iam delete-role --role-name p0-ec2-s3-read
aws iam get-role --role-name p0-ec2-s3-read 2>&1 | grep -c NoSuchEntity       # expect: 1
```

- **Cost note:** USD 0 (IAM has no charge). The instance costs ≈ USD 0.0154/h until part 1 runs.

### Lab 5 — NAT Gateway: create, prove, delete, in one sitting

- **Region:** `us-east-1`.
- **Task:** give a **private** instance (no public address, no inbound access) outbound internet through a NAT gateway; prove it; then delete the NAT gateway and release its address. Target: under 30 minutes in total.

> **Cost note: read this first.** A NAT gateway bills about **USD 0.045 per hour (≈ USD 1.10 per day) from the moment it is created**, plus about USD 0.005/h for its Elastic IP, even when nothing uses it. Plan 30 minutes for steps 2–5. If you need to stop early, run step 5: it's safe at any point.

**1. Check you're ready, then let the role write one proof file** (the private instance will report its internet address to your bucket). Re-use the same policy name so it *replaces* the Lab 4 version:

```bash
source ~/aws-devops-course/phases/phase-0/05-aws-core-cli/labs/p0-env.sh
eval "$(./vpc-up.sh)"            # VPC_ID, PRIVATE_SUBNET_A, PRIVATE_RTB, PUBLIC_SUBNET_A, SG_ID
: "${BUCKET:?}" "${PRIVATE_RTB:?}" "${PRIVATE_SUBNET_A:?}" "${LABS:?}"
aws s3api head-bucket --bucket "$BUCKET" && aws iam get-role --role-name p0-ec2-s3-read >/dev/null && echo ready
#   expect: ready.  An error here means the Lab 3 bucket or the Lab 4 role is missing: redo that part first.
cat > role-policy.json <<POLICY
{"Version":"2012-10-17","Statement":[
  {"Effect":"Allow","Action":"s3:GetObject","Resource":"arn:aws:s3:::$BUCKET/hello.txt"},
  {"Effect":"Allow","Action":"s3:PutObject","Resource":"arn:aws:s3:::$BUCKET/nat-proof/*"}]}
POLICY
aws iam put-role-policy --role-name p0-ec2-s3-read --policy-name p0-s3-access --policy-document file://role-policy.json
```

**2. Create the NAT gateway** (**billing starts now**) in a *public* subnet, with its own Elastic IP, and point the private route table at it:

```bash
ALLOC_ID="$(aws ec2 allocate-address --domain vpc \
  --tag-specifications 'ResourceType=elastic-ip,Tags=[{Key=Name,Value=p0-core-nat-eip},{Key=course,Value=aws-devops-platform},{Key=phase,Value=0}]' \
  --query AllocationId --output text)"
NAT_ID="$(aws ec2 create-nat-gateway --subnet-id "$PUBLIC_SUBNET_A" --allocation-id "$ALLOC_ID" \
  --tag-specifications 'ResourceType=natgateway,Tags=[{Key=Name,Value=p0-core-nat},{Key=course,Value=aws-devops-platform},{Key=phase,Value=0}]' \
  --query NatGateway.NatGatewayId --output text)"
aws ec2 wait nat-gateway-available --nat-gateway-ids "$NAT_ID"        # about 1–2 minutes
aws ec2 create-route --route-table-id "$PRIVATE_RTB" --destination-cidr-block 0.0.0.0/0 --nat-gateway-id "$NAT_ID"
```

**3. Launch the private instance.** No public address and no key. It reuses the VPC's security group: its only inbound rule is SSH from your address, and with no public address there is no way to reach this instance from the internet anyway. Its start-up script reports its internet address:

```bash
sed "s/__BUCKET__/$BUCKET/" "$LABS/nat-proof/userdata.sh" > nat-userdata.sh
grep -c "BUCKET=\"$BUCKET\"" nat-userdata.sh      # expect: 1 (your real bucket name is in the script)
AMI_ID="$(aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 --query Parameter.Value --output text)"
PRIV_ID="$(aws ec2 run-instances --image-id "$AMI_ID" --instance-type t3.micro --count 1 \
  --subnet-id "$PRIVATE_SUBNET_A" --security-group-ids "$SG_ID" \
  --iam-instance-profile Name=p0-ec2-s3-read --metadata-options HttpTokens=required \
  --user-data file://nat-userdata.sh \
  --tag-specifications \
    'ResourceType=instance,Tags=[{Key=Name,Value=p0-core-private},{Key=course,Value=aws-devops-platform},{Key=phase,Value=0}]' \
    'ResourceType=volume,Tags=[{Key=Name,Value=p0-core-private},{Key=course,Value=aws-devops-platform},{Key=phase,Value=0}]' \
  --query 'Instances[0].InstanceId' --output text)"
echo "private instance: $PRIV_ID (it has no public address)"
```

**4. Prove outbound works through NAT.** Wait for the proof file (up to about 5 minutes), then compare the address it saw with the NAT's Elastic IP:

```bash
for i in $(seq 1 30); do
  aws s3api head-object --bucket "$BUCKET" --key nat-proof/egress-ip.txt >/dev/null 2>&1 && break
  sleep 10
done
aws s3 cp "s3://$BUCKET/nat-proof/egress-ip.txt" -                                          # the address the internet saw
aws ec2 describe-addresses --allocation-ids "$ALLOC_ID" --query 'Addresses[0].PublicIp' --output text   # the NAT's Elastic IP
```

**5. Delete it, now.** Terminate the private instance, remove the route that points at the NAT gateway, delete the NAT gateway, and release the address, in that order:

```bash
aws ec2 terminate-instances --instance-ids "$PRIV_ID" >/dev/null
aws ec2 wait instance-terminated --instance-ids "$PRIV_ID"
aws ec2 delete-route --route-table-id "$PRIVATE_RTB" --destination-cidr-block 0.0.0.0/0
aws ec2 delete-nat-gateway --nat-gateway-id "$NAT_ID" >/dev/null
aws ec2 wait nat-gateway-deleted --nat-gateway-ids "$NAT_ID"
aws ec2 release-address --allocation-id "$ALLOC_ID"
```

- **Expected result:** the two addresses printed in step 4 are **identical**: the private instance (which has no public address of its own) reached the internet through the NAT gateway's Elastic IP. Without the NAT, the start-up script would have kept retrying and the file would never appear.
- **Verification command (graded):** no NAT gateway, no Elastic IP, no private instance and no default route may remain.

```bash
aws ec2 describe-nat-gateways --filter Name=vpc-id,Values="$VPC_ID" Name=state,Values=pending,available \
  --query 'NatGateways[].NatGatewayId' --output text                                    # expect: no output
aws ec2 describe-addresses --query 'Addresses[].PublicIp' --output text                  # expect: no output
aws ec2 describe-instances --filters Name=tag:Name,Values=p0-core-private Name=instance-state-name,Values=pending,running,stopping,stopped \
  --query 'Reservations[].Instances[].InstanceId' --output text                          # expect: no output
aws ec2 describe-route-tables --route-table-ids "$PRIVATE_RTB" \
  --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0']" --output text      # expect: no output
```

- **Teardown command:** step 5 above *is* the teardown. Don't skip it.
- **Cost note:** ≈ USD 0.05 for the NAT gateway and its address if you finish within the hour. **If left running: ≈ USD 1.47/day** (NAT 1.08 + Elastic IP 0.12 + private instance 0.25 + its disk 0.02; the private instance has no public address).

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** an instance in a public subnet "has no internet". Nobody can SSH to it. A security group rule for your address exists. The person who built it says "I added the internet gateway".
- **How to create the broken state:**

```bash
source ~/aws-devops-course/phases/phase-0/05-aws-core-cli/labs/p0-env.sh
bash "$LABS/debug-no-route/break.sh"
```

This builds a separate small VPC (`p0-debug-vpc`) and an instance (≈ USD 0.015/h). It prints the instance's address and a key file under `~/.ssh/`.

- **Symptom you will see:**

```bash
ssh -i ~/.ssh/p0-debug-key.pem -o ConnectTimeout=8 ec2-user@<address-it-printed>
# ssh: connect to host … port 22: Connection timed out
```

- **Your task:** a timeout means packets are being dropped or have nowhere to go (0.2). Walk the path **in this order**, one command per layer: **(1) the subnet's route table, (2) the internet gateway, (3) the security group, (4) the network ACL**. For each layer, note what you checked and whether it was fine. Find the single cause, fix it with **one** CLI command, and write one sentence about what was wrong and which command proved it. Don't recreate anything.

  Start from the instance: `aws ec2 describe-instances --filters Name=tag:Name,Values=p0-debug-vpc-ec2 --query 'Reservations[0].Instances[0].[InstanceId,SubnetId,VpcId,PublicIpAddress,State.Name]' --output text`. Then use `describe-route-tables`, `describe-internet-gateways`, `describe-security-groups` and `describe-network-acls` with `--filters` on the subnet or VPC ID.
- **Done when:**

```bash
ssh -i ~/.ssh/p0-debug-key.pem -o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new ec2-user@<address> 'echo reachable'
# expect: reachable      (sshd needs about a minute after boot; if it times out right after your fix, wait and retry once)
```

- **Teardown command:** run it as soon as you're done (the instance bills ≈ USD 0.015/h):

```bash
source ~/aws-devops-course/phases/phase-0/05-aws-core-cli/labs/p0-env.sh
DEBUG_ID="$(aws ec2 describe-instances --filters Name=tag:Name,Values=p0-debug-vpc-ec2 \
  Name=instance-state-name,Values=pending,running,stopping,stopped --query 'Reservations[].Instances[].InstanceId' --output text)"
if [ -n "$DEBUG_ID" ]; then
  aws ec2 terminate-instances --instance-ids $DEBUG_ID >/dev/null
  aws ec2 wait instance-terminated --instance-ids $DEBUG_ID
fi
aws ec2 delete-key-pair --key-name p0-debug-key
rm -f ~/.ssh/p0-debug-key.pem
if [ -x ./vpc-down.sh ]; then VPC_NAME=p0-debug-vpc ./vpc-down.sh      # your Lab 1 script…
else VPC_NAME=p0-debug-vpc bash ~/aws-devops-course/phases/phase-0/05-aws-core-cli/solutions/vpc-down.sh; fi   # …or the reference copy
# on DependencyViolation: wait 60 s and run the line above again
aws ec2 describe-vpcs --filters Name=tag:Name,Values=p0-debug-vpc --query 'Vpcs[].VpcId' --output text      # expect: no output
```

The diagnosis path and model explanations are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. Why use roles instead of long-lived access keys?
2. Security group vs network ACL: name three differences.
3. Two policies apply to a request: one `Allow s3:*`, one `Deny s3:DeleteBucket`. Is a `DeleteBucket` request allowed? A `ListBucket`? State the rule that decides.
4. What is the one thing that makes a subnet *public*? Which command shows it?
5. Why is a NAT gateway called a cost trap, and what two commands prove none is left?
6. Why must a NAT gateway sit in a *public* subnet, and what does the *private* subnet's route table contain?
7. In Lab 2, why did CloudShell time out instead of getting "connection refused"?
8. What does IMDSv2 add, and what would the `401` in Lab 4 have been with it turned off?

## 9. Teardown

Run in this order, from `~/p0-aws-core`, with `AWS_PROFILE=p0-admin AWS_REGION=us-east-1`. Each step is safe to run when its resource is already gone, so it also cleans up after any lab teardown you skipped.

```bash
source ~/aws-devops-course/phases/phase-0/05-aws-core-cli/labs/p0-env.sh     # sets BUCKET, moves to ~/p0-aws-core

# your vpc-down.sh if you have it, otherwise the course's reference copy
down() {
  if [ -x ./vpc-down.sh ]; then ./vpc-down.sh
  else bash ~/aws-devops-course/phases/phase-0/05-aws-core-cli/solutions/vpc-down.sh; fi
}

# 1. Instances (Lab 2, Lab 5, the debugging lab): terminate and wait
IDS="$(aws ec2 describe-instances --filters Name=tag:course,Values=aws-devops-platform \
  Name=instance-state-name,Values=pending,running,stopping,stopped --query 'Reservations[].Instances[].InstanceId' --output text)"
if [ -n "$IDS" ]; then aws ec2 terminate-instances --instance-ids $IDS >/dev/null; aws ec2 wait instance-terminated --instance-ids $IDS; fi

# 2. NAT gateways: delete and wait until "deleted" (Lab 5 should already have done this)
for n in $(aws ec2 describe-nat-gateways --filter Name=tag:course,Values=aws-devops-platform Name=state,Values=pending,available \
    --query 'NatGateways[].NatGatewayId' --output text); do
  aws ec2 delete-nat-gateway --nat-gateway-id "$n" >/dev/null
  aws ec2 wait nat-gateway-deleted --nat-gateway-ids "$n"
done

# 3. Elastic IPs: release (only possible after the NAT gateway is deleted)
for a in $(aws ec2 describe-addresses --filters Name=tag:course,Values=aws-devops-platform --query 'Addresses[].AllocationId' --output text); do
  aws ec2 release-address --allocation-id "$a"
done

# 4. Key pairs and their files
aws ec2 delete-key-pair --key-name p0-core-key  >/dev/null 2>&1
aws ec2 delete-key-pair --key-name p0-debug-key >/dev/null 2>&1
rm -f ~/.ssh/p0-core-key.pem ~/.ssh/p0-debug-key.pem

# 5. Networks: security groups, route tables, subnets, internet gateway, VPC
down
VPC_NAME=p0-debug-vpc down
VPC_NAME=p0-hand down

# 6. The bucket: empty it, then delete it
aws s3 rm "s3://$BUCKET" --recursive >/dev/null 2>&1
aws s3api delete-bucket --bucket "$BUCKET" 2>/dev/null

# 7. The role and instance profile (remove the role from the profile first)
aws iam remove-role-from-instance-profile --instance-profile-name p0-ec2-s3-read --role-name p0-ec2-s3-read 2>/dev/null
aws iam delete-instance-profile --instance-profile-name p0-ec2-s3-read 2>/dev/null
aws iam delete-role-policy --role-name p0-ec2-s3-read --policy-name p0-s3-access 2>/dev/null
aws iam delete-role --role-name p0-ec2-s3-read 2>/dev/null

# 8. Local files from the labs (your vpc-up.sh / vpc-down.sh stay)
rm -f ~/p0-aws-core/hello.txt ~/p0-aws-core/*.json ~/p0-aws-core/nat-userdata.sh
```

If `vpc-down.sh` refuses, it names what is still inside: deal with that first (step 1 or 2), then run it again. If it fails with `DependencyViolation` right after step 1 or 2, AWS is still releasing a network interface: wait 60 seconds and run step 5 again.

**Confirm nothing is left** (each expectation is "nothing found"):

```bash
aws ec2 describe-nat-gateways --filter Name=state,Values=pending,available Name=tag:course,Values=aws-devops-platform --query 'NatGateways[].NatGatewayId' --output text   # expect: no output
aws ec2 describe-addresses --query 'Addresses[].PublicIp' --output text                                                                                                   # expect: no output
aws ec2 describe-vpcs --filters Name=tag:course,Values=aws-devops-platform --query 'Vpcs[].VpcId' --output text                                                            # expect: no output
aws s3api head-bucket --bucket "$BUCKET" 2>&1 | grep -c "Not Found"                                                                                                        # expect: 1
aws iam get-role --role-name p0-ec2-s3-read 2>&1 | grep -c NoSuchEntity                                                                                                    # expect: 1
aws iam get-instance-profile --instance-profile-name p0-ec2-s3-read 2>&1 | grep -c NoSuchEntity                                                                            # expect: 1
aws ec2 describe-key-pairs --filters Name=key-name,Values=p0-core-key,p0-debug-key --query 'KeyPairs[].KeyName' --output text                                              # expect: no output
aws ec2 describe-volumes --filters Name=tag:course,Values=aws-devops-platform --query 'Volumes[].VolumeId' --output text                                                   # expect: no output

# all-region sweep for instances (expect: no output)
for r in $(aws ec2 describe-regions --query 'Regions[].RegionName' --output text); do
  aws ec2 describe-instances --region "$r" --filters Name=instance-state-name,Values=pending,running,stopping,stopped \
    --query 'Reservations[].Instances[].InstanceId' --output text | sed "s/^/$r\t/"
done
```

Kept on purpose: the AWS CLI profile, the `p0-` guardrails from 0.0 (budget, alarms), your `vpc-up.sh` and `vpc-down.sh` scripts in `~/p0-aws-core` (kept for reuse), and the course clone. Old EC2 addresses may remain in `~/.ssh/known_hosts`: harmless, but if AWS later gives you a reused address and SSH warns "host key changed", remove that line with `ssh-keygen -R <address>`.

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-11-19. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** AWS CLI 2.33.14. The Amazon Linux 2023 image ID is resolved from AWS's public parameter at run time: **write down the ID Lab 2 prints** when you run it. Prices in section 4 were checked 2026-12-12 against AWS price-list feeds (the NAT gateway rate from the VPC pricing page only; re-confirm it on the human run). That is a pricing check, not a run of the module.
- **Notes (author dry-run, not a verification):** `vpc-up.sh` and `vpc-down.sh` (the reference versions in `solutions/`), the S3, IAM role and instance-profile commands, the Elastic IP / NAT gateway / route / waiter / delete sequence, the teardown loops and the debugging-lab `break.sh` were run against a local **mock** of AWS, which found and fixed a real tagging bug in `vpc-up.sh`. A mock proves the command syntax and the script logic, **not** real AWS behaviour. **Not run against real AWS:** all of it. In particular not observed: NAT gateway and instance timings, the `DependencyViolation` message text, `AccessDenied` / `UnauthorizedOperation` wording, the IMDSv2 `401`, `aws iam simulate-custom-policy` output (the mock doesn't support it, so the `explicitDeny` / `allowed` lines come from AWS's documentation), whether Amazon Linux 2023 ships the AWS CLI by default (the lab assumes it does), and CloudShell behaviour.
