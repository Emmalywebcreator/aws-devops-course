---
phase: "phase-0"
moduleId: "0.6"
title: "Capstone mini-project + Phase 0 gate"
goal: "Build and tear down a tiny AWS stack running orders-api from two scripts, and pass the Phase 0 exit gate."
timeEstimate: "6-9h"
costEstimate: "<$1"
costAssumptions: "us-east-1, on-demand, no free tier assumed; prices checked 2026-12-12 against AWS price-list feeds; one t3.micro + its public IPv4 + 8 GiB gp3 for at most 6 h in total; no NAT Gateway, no Elastic IP; if you skip teardown ≈ $0.39/day"
lastVerified: null
prerequisites: ["0.0", "0.1", "0.2", "0.3", "0.4", "0.5"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "awscli": "2.33.14"
  "bash": "5.2.21"
  "git": "2.43.0"
  "openssh": "9.6p1"
  "python3": "3.12.3"
---

# Phase 0 · Module 0.6 — Capstone mini-project + Phase 0 gate

## 1. Goal

Build and tear down a tiny AWS stack running orders-api from two scripts, and pass the Phase 0 exit gate.

## 2. Prerequisites

- **Modules:** every Phase 0 module on your path (see [the gate rules](../../../assessments/gate-rules.md), Part 1):
  - [0.0 Account safety & billing guardrails](../00-account-safety/module.md): a safe account, the `p0-admin` profile, `aws login`, the budget and billing alarm the gate checks.
  - [0.1 Linux & the shell](../01-linux-shell/module.md): scripts, `chmod`, `systemctl`.
  - [0.2 Networking fundamentals](../02-networking/module.md): CIDR, routing, "timeout vs refused".
  - [0.3 Git & GitHub workflows](../03-git-github/module.md): a repo, an SSH key for GitHub, never committing secrets.
  - [0.4 Python for ops](../04-python-ops/module.md): reading a small Python program, `python3` 3.12.3.
  - [0.5 AWS core mental model + CLI](../05-aws-core-cli/module.md): VPC, EC2, S3 and IAM from the CLI; `vpc-up.sh` / `vpc-down.sh`.
- **Tools installed:** AWS CLI 2.33.14 (0.0), `git` 2.43.0 and OpenSSH (0.3), `python3` 3.12.3 (0.4), `curl`.
- **Access:** your AWS account and admin user, and your GitHub account. In every terminal: `export AWS_PROFILE=p0-admin AWS_REGION=us-east-1`, and `aws login --profile p0-admin` if your session has expired.
- Update the course clone for the lab files: `git -C ~/aws-devops-course pull`.

**This module is the Phase 0 exit gate. It is never skipped.** The gate itself, with all four parts (A–D) and every check, is in [`assessments/gate-rules.md`](../../../assessments/gate-rules.md), Part 2. This module builds what Gate C checks, and Lab 6 collects the evidence for all four parts. If one part doesn't pass, you fix only that part and re-check it; parts that already passed still count. Re-checking Gate C once is normal.

## 3. Time estimate

**6–9 hours**, best spread over two or three sittings. Each sitting that leaves AWS resources running ends with a teardown (the labs say when).

| Lab | Time |
|---|---|
| 1 — The capstone repo, and orders-api on your own machine | 0.5–1 h |
| 2 — `build.sh`: the stack from a script | 2–3 h |
| 3 — Prove it works, and that only you can reach it | 0.5 h |
| 4 — The first teardown (it fails), then the debugging lab | 1–1.5 h |
| 5 — Rebuild, tear down in one clean run, Gate C evidence | 0.5–1 h |
| 6 — Gates A, B and D: evidence, explanations and write-up | 1.5–2 h |

**Order matters once:** do Lab 4, then the debugging lab (section 7), then Lab 5.

## 4. Cost estimate

**Under USD 1** (about USD 0.12) if you follow the teardown steps. Prices are on-demand list prices for `us-east-1`, **checked 2026-12-12** against AWS's price-list feeds. Pricing pages: https://aws.amazon.com/ec2/pricing/on-demand/, https://aws.amazon.com/vpc/pricing/ (public IPv4), https://aws.amazon.com/ebs/pricing/, https://aws.amazon.com/s3/pricing/.

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| EC2 `t3.micro` (Linux, on-demand) | while it exists | USD 0.0104/h | three or four builds (Labs 2–4, the debugging lab, Lab 5), at most 6 h in total: 6 × 0.0104 | ≈ USD 0.06 |
| Public IPv4 address (auto-assigned to the instance) | **yes, every hour** | USD 0.005/h | at most 6 h: 6 × 0.005 | ≈ USD 0.03 |
| EBS 8 GiB gp3 root volume | while it exists | USD 0.08/GB-month | at most 6 h | < USD 0.01 |
| S3 bucket: a few small log files, kept in versions | no (storage is cents) | USD 0.023/GB-month; PUT/LIST USD 0.005 per 1,000 requests, GET USD 0.0004 per 1,000 | a few KB, about 50 requests: 50 × 0.005 / 1,000 | < USD 0.01 |
| Gate B: re-running 0.5's debugging lab, **only if** you didn't keep its output | while it exists | ≈ USD 0.0154/h (instance + public address) | at most 1 h | ≈ USD 0.02 |
| VPC, subnet, internet gateway, route table, security group | no | no charge | all labs | USD 0 |
| Data out to the internet (your `curl` requests) | per GB | USD 0.09/GB after the first 100 GB per month, which are free for the whole account | a few KB | USD 0 |

- **There is no NAT Gateway and no Elastic IP in this module.** The instance sits in a public subnet and gets an auto-assigned public address, so nothing needs a NAT (0.5 Lab 5 showed what that would cost).
- **Total if you follow the teardown steps:** under USD 1 (the table adds to about USD 0.12).
- **If you skip teardown: about USD 0.39/day.** Instance 0.0104 × 24 = **0.25**; its public address 0.005 × 24 = **0.12**; its disk 8 × 0.08 / 30 = **0.02**; the bucket rounds to 0. Sum: 0.25 + 0.12 + 0.02 = **0.39**. If you also left a Gate B re-run of 0.5's debugging lab running, add 0.0154 × 24 ≈ **0.37/day** for it.
- **`t3` CPU credits:** `t3` instances start in "unlimited" mode, which adds USD 0.05 per vCPU-hour if the CPU runs above its baseline for long enough to use up its credits. orders-api idles at almost zero CPU, so this assumes no such charge. Source: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/burstable-performance-instances-unlimited-mode.html
- **Free tier:** not assumed (see 0.0). These are the plain on-demand figures.

## 5. Concepts

> Each concept is short and used straight away in a lab. Everything else you need was taught in 0.0–0.5.

### Infrastructure from a script

- **Problem it solves:** in 0.5 you typed commands one at a time. That works once. Doing it again next week, or on a colleague's account, means remembering every command, in the right order, with the right IDs. Nobody can review clicks or half-remembered commands either.
- **How it works:** put the commands in a file, `build.sh`, and keep it in Git. Now the stack is **repeatable** (run the file again), **reviewable** (read the file, or a diff of it) and **reversible** (a second file, `teardown.sh`, undoes it). The AWS Console becomes something you use only to *confirm* what a script did, never to build. Infrastructure-as-code tools automate exactly this; this module does it with plain shell so you see every step.
- **Applied in:** Labs 2, 4 and 5.

### Tags and idempotency: how a script finds what it built

- **Problem it solves:** a script that blindly creates things makes a second VPC every time you run it, and a teardown script can't delete what it can't find.
- **How it works:** every resource gets the same three tags: `Name=p0-capstone…`, `course=aws-devops-platform`, `phase=0`. Before creating anything, `build.sh` **looks it up by its tags**; if it's there, it reuses it. That makes the script **idempotent** (0.5: safe to run twice; the second run changes nothing). `teardown.sh` uses the same lookups to find what to delete. And the gate uses the tags to prove nothing is left: `aws resourcegroupstaggingapi get-resources` lists every tagged resource that still exists.
- **The command that shows it:** `aws resourcegroupstaggingapi get-resources --tag-filters Key=phase,Values=0 --query 'ResourceTagMappingList[].ResourceARN'`
- **Applied in:** Labs 2, 3 and 5.
- **Source:** https://docs.aws.amazon.com/resourcegroupstagging/latest/APIReference/API_GetResources.html

### Running an app as a service on a new server: user data and systemd

- **Problem it solves:** a brand-new instance runs nothing of yours, and you don't want to SSH in and start the app by hand (and then lose it on the next reboot).
- **How it works:** two pieces you've met separately:
  - **User data** is a script you hand to EC2 at launch. On Amazon Linux it runs **once, as root, on the first boot**. `build.sh` uses it to copy orders-api onto the server and start it. Because it runs only on the first boot, changing the app later means a *new* instance: tear down, build again.
  - **systemd** (0.1) keeps the app running: it starts orders-api at boot and restarts it if it crashes. The service file says *what* to run and *as whom*. `DynamicUser=yes` makes systemd invent a throwaway, unprivileged user for the app, so it never runs as root.

  This instance has **no SSH key and no port 22 open**: one fewer key to lose, and one fewer door. To see what happened at boot without logging in, ask EC2 for the instance's **console output** (what the server printed to its screen while starting).
- **The command that shows it:** `aws ec2 get-console-output --instance-id <id> --latest --output text`
- **Applied in:** Labs 2 and 3.
- **Sources:** user data: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/user-data.html · `DynamicUser`: https://www.freedesktop.org/software/systemd/man/latest/systemd.exec.html · console output: https://awscli.amazonaws.com/v2/documentation/api/latest/reference/ec2/get-console-output.html

### Teardown order, and two things that look deleted but aren't

- **Problem it solves:** a teardown that stops halfway leaves things billing, and the error messages don't say "you did it in the wrong order".
- **How it works:** delete in the **reverse order of building**: the instance first, then security group, route table, subnet, internet gateway, and the VPC last (0.5 Lab 1). Two traps catch almost everyone once:
  1. **"Terminated" isn't instant.** `terminate-instances` only *starts* termination. For a minute or so the instance is `shutting-down`, and its network interface still sits in the subnet and still uses the security group. Delete either one too early and AWS answers `DependencyViolation`. The fix is to **wait** until the state is `terminated`.
  2. **A versioned bucket keeps everything.** With versioning on, overwriting or "deleting" an object keeps the old version; a delete only adds a **delete marker** on top. So `aws s3 rm --recursive` makes the bucket *look* empty, but every old version is still there and `delete-bucket` says `BucketNotEmpty`. You have to delete each version (and each delete marker) by its version ID.
- **The command that shows it:** `aws ec2 describe-instances --instance-ids <id> --query 'Reservations[0].Instances[0].State.Name'` and `aws s3api list-object-versions --bucket <b>`
- **Applied in:** Lab 4, the debugging lab and Lab 5.
- **Sources:** instance states: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-instance-lifecycle.html · `DependencyViolation` on a security group still in use: https://docs.aws.amazon.com/AWSEC2/latest/APIReference/API_DeleteSecurityGroup.html · a bucket must hold no versions or delete markers: https://docs.aws.amazon.com/AmazonS3/latest/API/API_DeleteBucket.html · versioning: https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html · emptying a bucket: https://docs.aws.amazon.com/AmazonS3/latest/userguide/empty-bucket.html

### What you're building

```text
 your computer (your public IPv4)
        │  HTTP, TCP 8000
        ▼
 ┌──────────────────── VPC p0-capstone  10.60.0.0/16 ─────────────────────┐
 │  internet gateway p0-capstone-igw                                      │
 │        │                                                               │
 │  route table p0-capstone-rtb: 10.60.0.0/16 → local, 0.0.0.0/0 → igw    │
 │        │                                                               │
 │  public subnet p0-capstone-public 10.60.1.0/24 (one AZ, public IPs on) │
 │        │                                                               │
 │  security group p0-capstone-sg: TCP 8000 from <your IP>/32 only        │
 │        │                                                               │
 │  EC2 p0-capstone-ec2 (t3.micro, Amazon Linux 2023, IMDSv2, no key)     │
 │     └─ systemd: orders-api on :8000   GET /health  GET /version        │
 └────────────────────────────────────────────────────────────────────────┘
 S3 bucket p0-capstone-<account-id>-us-east-1 (versioning on, no public access): build-logs/latest.log
```

**The app is `orders-api`.** In this module it is the smallest possible version: Python's standard library only, two endpoints. `GET /health` answers `{"status":"ok"}`. `GET /version` answers `{"version":"<APP_VERSION>"}`, and `build.sh` sets `APP_VERSION` to your repo's current Git commit, so you can always tell *which code* is running.

## 6. Labs

> **Region:** `us-east-1` for every lab that touches AWS. Run `export AWS_PROFILE=p0-admin AWS_REGION=us-east-1` in every new terminal.
>
> **Names and tags:** every AWS resource this module creates is named `p0-capstone…` and tagged `course=aws-devops-platform` and `phase=0`. The gate's checks rely on that.
>
> **Working folder:** your capstone repo, `~/p0-capstone`. Course files are referenced as `$CAP`:
>
> ```bash
> export CAP=~/aws-devops-course/phases/phase-0/06-capstone/labs
> ```
>
> **Coming back in a new terminal:** `cd ~/p0-capstone`, set the two exports above, and run `eval "$(./build.sh)"`. Because `build.sh` is idempotent, that only *finds* your stack and sets `$BUCKET`, `$INSTANCE_ID`, `$APP_URL` and the rest again. (If the stack was torn down, it builds a new one, which is what Lab 5 wants anyway.) **Exception:** during the debugging lab, don't run `build.sh`; section 7 says what to run instead.

### Lab 1 — The capstone repo, and orders-api on your own machine

- **Region:** none (local and GitHub only).
- **Task:** create the `p0-capstone` repo, add the app and its service file, run the app locally, and push the repo to a **private** GitHub repo.

**1. The repo and its files:**

```bash
export CAP=~/aws-devops-course/phases/phase-0/06-capstone/labs
mkdir -p ~/p0-capstone && cd ~/p0-capstone
git init -b main
mkdir -p app deploy docs
cp "$CAP/app/orders_api.py" app/
cp "$CAP/app/orders-api.service" deploy/
cp "$CAP/templates/phase-0-exit-evidence.md" .
cp "$CAP/templates/writeup.md" docs/
printf '%s\n' '*.log' '.env' '*.pem' > .gitignore
```

Read `app/orders_api.py` (about 50 lines) and `deploy/orders-api.service` before going on. You should be able to say what each endpoint returns and which user the service runs as.

**2. Run it on your machine.** `&` starts it in the background of this terminal (0.1), so you can `curl` it from the same terminal:

```bash
APP_VERSION=local python3 app/orders_api.py &
sleep 1
curl -s http://127.0.0.1:8000/health; echo
curl -s http://127.0.0.1:8000/version; echo
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8000/nope
kill %1                                   # stop it (%1 = the first background job of this terminal)
```

If the first line says `Address already in use`, something else (perhaps 0.4's stub API) already listens on port 8000: stop it, or run this one with `PORT=8001` and use `:8001`.

**3. Commit, and push to a private GitHub repo.** You need an SSH key that GitHub accepts. 0.3's teardown deleted its practice key, so make a new one for this repo, exactly as in 0.3 Lab 3 steps 1–3 (key `p0_capstone_ed25519`, title `p0-capstone`):

```bash
ssh-keygen -t ed25519 -C "p0-capstone" -N "" -f ~/.ssh/p0_capstone_ed25519
cat ~/.ssh/p0_capstone_ed25519.pub        # add this line on GitHub (UI as of 2026-11-18): Settings → SSH and GPG keys → New SSH key
ssh -i ~/.ssh/p0_capstone_ed25519 -o IdentitiesOnly=yes -T git@github.com     # expect: Hi <you>! You've successfully authenticated…
```

Create an empty **private** repo named `p0-capstone` on GitHub (UI as of 2026-11-18, from 0.3 Lab 3 step 4; not re-checked): **+** → **New repository**, **Private**, no README, no `.gitignore`, no license. Then:

```bash
cd ~/p0-capstone
git add .
git commit -m "orders-api (Phase 0 edition) and evidence templates"
git config core.sshCommand "ssh -i $HOME/.ssh/p0_capstone_ed25519 -o IdentitiesOnly=yes"
git remote add origin git@github.com:<you>/p0-capstone.git
git push -u origin main
```

- **Expected result:** locally, `{"status":"ok"}`, `{"version":"local"}` and `404`. The push ends with `branch 'main' set up to track 'origin/main'`.
- **Verification command:**

```bash
cd ~/p0-capstone
git ls-files                                   # expect: .gitignore, app/orders_api.py, deploy/orders-api.service, docs/writeup.md, phase-0-exit-evidence.md
[ "$(git rev-parse main)" = "$(git ls-remote origin refs/heads/main | cut -f1)" ] && echo "main matches GitHub"   # expect: main matches GitHub
```

- **Teardown command:** none now. The repo is a gate deliverable and stays. (Section 9 says what to remove once the gate is passed.)
- **Cost note:** USD 0.

### Lab 2 — `build.sh`: the stack from a script

- **Region:** `us-east-1`.
- **Task:** write `build.sh` in your repo so that it meets the contract below, run it, and run it again to prove it's idempotent.

> This is the biggest piece of the capstone, and it's meant to be. You've done every step before in 0.5; here you put them in one file. Start from your 0.5 `vpc-up.sh` if you like. Build it a resource at a time: add the VPC, run the script twice, check the second run creates nothing; then the internet gateway; and so on. A run that fails halfway isn't a disaster: fix the script and run it again, which is exactly what idempotency is for.

Start the file, make it runnable, and commit the empty start:

```bash
cd ~/p0-capstone
printf '#!/usr/bin/env bash\nset -euo pipefail\nexport AWS_REGION=us-east-1\n' > build.sh
chmod +x build.sh
```

**The `build.sh` contract** (Gate C depends on points 1, 2 and 6):

1. **Region `us-east-1`, always.** The script sets `AWS_REGION=us-east-1` itself.
2. **Every resource** is tagged `Name` (`p0-capstone`, or `p0-capstone-<part>`), `course=aws-devops-platform` and `phase=0`. That includes what `run-instances` creates alongside the instance: give it extra `--tag-specifications` entries for `ResourceType=volume` (its disk) and `ResourceType=network-interface`.
3. It builds, in this order:
   - a VPC `10.60.0.0/16` with DNS hostnames on;
   - an internet gateway, attached to it;
   - **one** public subnet `10.60.1.0/24` in one AZ, which auto-assigns public IPv4 addresses;
   - a route table with `0.0.0.0/0 → the internet gateway`, associated with that subnet;
   - a security group `p0-capstone-sg` with exactly one inbound rule: **TCP 8000 from your current public IPv4 `/32`**. If your address has changed since the last run, the old rule is removed;
   - an S3 bucket `p0-capstone-<account-id>-us-east-1` with all four Block Public Access settings on and **versioning enabled**;
   - one `t3.micro` instance `p0-capstone-ec2`. **Launch settings:** Amazon Linux 2023 (image ID from the SSM parameter `/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64`, as in 0.5 Lab 2), `--metadata-options HttpTokens=required` (IMDSv2, 0.5), **no key pair**, in the public subnet, with the security group.
   - **What its user data does:** copies `app/orders_api.py` to `/opt/orders-api/`; copies `deploy/orders-api.service` to `/etc/systemd/system/`, with the placeholder `__APP_VERSION__` in that file swapped for your commit (`sed "s/__APP_VERSION__/$(git rev-parse --short HEAD)/"`); then runs `systemctl enable --now orders-api`.
4. **Idempotent:** every resource is looked up by its tags (or its name, for the bucket and security group) before it's created. A second run creates nothing new and prints the same IDs.
5. **Waits** until `http://<public IP>:8000/health` answers (poll it with `curl -fsS -m 3`, every 10 s, for up to 5 minutes), and if it never does, prints the `get-console-output` command to look at.
6. **Prints** on **stdout**, and only there, these `KEY=VALUE` lines: `VPC_ID`, `IGW_ID`, `SUBNET_ID`, `RTB_ID`, `SG_ID`, `BUCKET`, `INSTANCE_ID`, `PUBLIC_IP`, `APP_URL`. Progress messages go to **stderr** (`echo "…" >&2`). That's what makes `eval "$(./build.sh)"` work.
7. Uploads a log of its own run to `s3://<bucket>/build-logs/latest.log`. The key is the **same every run**, so with versioning on, the bucket keeps one version per run.
8. **No NAT gateway, no Elastic IP, no hard-coded IDs.** The account ID comes from `aws sts get-caller-identity`.

**One pattern does almost all of it: look up, and create only if missing.** Here it is once, for the security group, labelled. The other resources follow the same shape:

```bash
SG_ID="$(aws ec2 describe-security-groups \
  --filters "Name=vpc-id,Values=$VPC_ID" "Name=group-name,Values=p0-capstone-sg" \
  --query 'SecurityGroups[0].GroupId' --output text)"             # 1. look it up (in THIS VPC, by name)
if [ "$SG_ID" = "None" ]; then                                    # 2. --output text prints None when nothing matched
  echo "creating security group" >&2                              # 3. progress to stderr, never stdout
  SG_ID="$(aws ec2 create-security-group --group-name p0-capstone-sg --description "p0 capstone" \
    --vpc-id "$VPC_ID" --tag-specifications \
    "ResourceType=security-group,Tags=[{Key=Name,Value=p0-capstone-sg},{Key=course,Value=aws-devops-platform},{Key=phase,Value=0}]" \
    --query GroupId --output text)" || exit 1                     # 4. create it, tagged, and keep its ID
fi
```

Four tips:
- **Getting the files onto the server.** User data is a single script, so put the files *inside* it. `base64 < app/orders_api.py | tr -d '\n'` turns a file into one line of safe characters, and `echo '<that line>' | base64 -d > /opt/orders-api/orders_api.py` turns it back on the server. Write the user-data script to a temporary file with a heredoc **without** quotes (0.5 Lab 3), so `$APP_B64` is filled in, and pass it with `--user-data file://<that file>`.
- **Your public address.** `curl -4 -s https://checkip.amazonaws.com` (0.5 Lab 2).
- **Your 0.5 lessons still apply.** `--output text` prints `None` when nothing is found. `set -euo pipefail` stops the script at a failed command, **but not inside a function called as `X="$(my_function)"`**: there it keeps going, so end each `aws` call inside such a function with `|| exit 1`, and check the result isn't empty. Filter lookups for things that live inside the VPC (subnet, route table, security group, instance) on the VPC ID too.
- **Pinning the app version.** `git rev-parse --short HEAD` needs at least one commit, which Lab 1 made. Commit `build.sh` before your "real" runs, so `/version` names a commit that contains it.

Stuck? Compare with `~/aws-devops-course/phases/phase-0/06-capstone/solutions/build.sh` after a real try. Then:

```bash
cd ~/p0-capstone
git add build.sh && git commit -m "build.sh: the capstone stack from a script"
./build.sh                    # a full run: KEY=VALUE lines at the end (3–6 minutes if it has to launch the instance)
./build.sh                    # again: no "creating" lines, the same IDs
```

- **Expected result:** once everything exists, a run ends with `app is up` (or your own message) and the nine `KEY=VALUE` lines. (If you built it up a resource at a time, most "creating" lines appeared on earlier runs; that's fine.) The run after that prints no "creating" lines and **the same** `VPC_ID`, `INSTANCE_ID` and `BUCKET`. Write down the **AMI ID** it prints (or that you looked up): it goes in your evidence file.
- **Verification command:**

```bash
eval "$(./build.sh)"
curl -s "$APP_URL/health"; echo                     # expect: {"status":"ok"}
aws ec2 describe-vpcs --filters Name=tag:Name,Values=p0-capstone --query 'length(Vpcs)'                                      # expect: 1
aws ec2 describe-instances --filters Name=tag:Name,Values=p0-capstone-ec2 Name=instance-state-name,Values=pending,running \
  --query 'length(Reservations[].Instances[])'                                                                                # expect: 1
aws resourcegroupstaggingapi get-resources --tag-filters Key=course,Values=aws-devops-platform Key=phase,Values=0 \
  --query 'ResourceTagMappingList[].ResourceARN' --output text | tr '\t' '\n' | grep -cx "arn:aws:s3:::$BUCKET"                 # expect: 1 (the bucket is among the tagged resources)
```

- **Teardown command:** if you go on to Labs 3 and 4 now, skip this. **Whenever you stop for the day, tear the stack down**: the instance bills every hour. Lab 4 is where you'll make your own teardown script work; until then use the course's reference copy (just run it; reading it now spoils the debugging lab):

```bash
cd ~/p0-capstone && bash ~/aws-devops-course/phases/phase-0/06-capstone/solutions/teardown.sh
aws ec2 describe-vpcs --filters Name=tag:Name,Values=p0-capstone --query 'Vpcs[].VpcId' --output text     # expect: no output
aws s3api head-bucket --bucket "p0-capstone-$(aws sts get-caller-identity --query Account --output text)-us-east-1" 2>&1 | grep -c "Not Found"   # expect: 1
```

  Coming back later: `eval "$(./build.sh)"` builds a fresh stack.
- **Cost note:** ≈ USD 0.0154/h while the stack exists (instance 0.0104 + public address 0.005), plus a few cents a month for the disk. **If left running: ≈ USD 0.39/day.**

### Lab 3 — Prove it works, and that only you can reach it

- **Region:** `us-east-1`.
- **Task:** prove four things with commands: the app answers, it runs the code you committed, nobody else can reach it, and the bucket holds one log version per build.

```bash
cd ~/p0-capstone
eval "$(./build.sh)"                                  # finds the stack; adds one more build log version

# 1. The app answers, and runs your commit
curl -s "$APP_URL/health"; echo                       # {"status":"ok"}
curl -s "$APP_URL/version"; echo                      # {"version":"<7 characters>"}
git rev-parse --short HEAD                            # the same 7 characters
curl -s -o /dev/null -w '%{http_code}\n' "$APP_URL/nope"    # 404

# 2. The firewall: one port, one address
aws ec2 describe-security-groups --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions[].FromPort' --output text            # 8000
aws ec2 describe-security-groups --group-ids "$SG_ID" --query 'SecurityGroups[0].IpPermissions[].IpRanges[].CidrIp' --output text   # <your IP>/32

# 3. The build logs: one version per run of build.sh
aws s3api list-object-versions --bucket "$BUCKET" --prefix build-logs/ --query 'length(Versions)'   # 3 or more
aws s3 cp "s3://$BUCKET/build-logs/latest.log" - | head -3                                           # this run's log

# 4. What the server did at boot, without logging in
aws ec2 get-console-output --instance-id "$INSTANCE_ID" --latest --output text | grep -i 'orders-api' | head -5
```

**Now prove somebody else can't reach it.** Open AWS CloudShell (0.0 shows how; *Console UI as of 2026-11-19, not re-checked: the CloudShell icon is in the top bar*). CloudShell has a different public address from your computer. Type your instance's address in:

```bash
curl -s -m 5 http://<PUBLIC_IP>:8000/health; echo "curl exit code: $?"
```

- **Expected result:**
  - Steps 1–3 print what the comments say.
  - Step 4 prints lines from the start-up script, such as `+ systemctl enable --now orders-api`. If it prints nothing, the console output may not be ready yet; try again in a minute.
  - CloudShell prints `curl exit code: 28` after 5 seconds: a **timeout**. The security group silently drops packets from any address but yours, so CloudShell never gets an answer. That's the "timeout, not refused" pattern from 0.2.
- **Verification command:**

```bash
[ "$(curl -s "$APP_URL/version")" = "{\"version\":\"$(git rev-parse --short HEAD)\"}" ] && echo "running my commit"   # expect: running my commit
```

  If it doesn't match, you committed after the instance was built. User data runs only on first boot, so the server still has the older code. That's fine for now; Lab 5's rebuild will match.
- **Teardown command:** as Lab 2. If you go straight on to Lab 4, skip it: Lab 4 *is* the teardown.
- **Cost note:** as Lab 2.

### Lab 4 — The first teardown (it fails)

- **Region:** `us-east-1`.
- **Task:** take the first-draft teardown script from the course, run it against your stack, and see it fail part-way. Then go to the debugging lab (section 7) to find out why and fix it.

Read the draft first (`$CAP/teardown-draft/teardown.sh`, about 60 lines). It finds each resource by its tags and deletes it in reverse order, which looks right. Then:

```bash
cd ~/p0-capstone
cp "$CAP/teardown-draft/teardown.sh" teardown.sh
chmod +x teardown.sh
git add teardown.sh && git commit -m "teardown.sh: first draft"      # keep the broken version in history; your write-up can point at it
./teardown.sh; echo "exit code: $?"
```

- **Expected result:** it **fails** with a non-zero exit code partway through, leaving some resources behind. **This failure is planned, and nothing is damaged:** your stack is just half deleted. The draft has already started terminating the instance, so what's left (network and bucket) costs nothing. Copy the exact error message into your notes now: it's the "what I broke" of your write-up.
- **Verification command:** see what's still there:

```bash
aws resourcegroupstaggingapi get-resources --tag-filters Key=course,Values=aws-devops-platform Key=phase,Values=0 \
  --query 'ResourceTagMappingList[].ResourceARN' --output text | tr '\t' '\n'
# expect: some p0-capstone resources still listed (which ones tells you where it stopped)
```

- **Teardown command:** the debugging lab. If you have to stop now, finish the job with the reference copy and confirm it:

```bash
cd ~/p0-capstone && bash ~/aws-devops-course/phases/phase-0/06-capstone/solutions/teardown.sh
aws ec2 describe-vpcs --filters Name=tag:Name,Values=p0-capstone --query 'Vpcs[].VpcId' --output text     # expect: no output
aws s3api head-bucket --bucket "p0-capstone-$(aws sts get-caller-identity --query Account --output text)-us-east-1" 2>&1 | grep -c "Not Found"   # expect: 1
```

  Next time, get the broken state back: `./build.sh`, then the draft `./teardown.sh` again.
- **Cost note:** until the instance is terminated, as Lab 2. Once only the network and bucket are left: USD 0 (they don't bill).

> **Stop here: do the debugging lab (section 7) now,** then come back to Lab 5.

### Lab 5 — Rebuild, tear down in one clean run, Gate C evidence

- **Region:** `us-east-1`.
- **Task:** with your fixed `teardown.sh` from the debugging lab, prove the whole cycle works: build from nothing, tear down in **one** run, and show it's clean with the gate's own checks.

```bash
cd ~/p0-capstone
git status --short                    # commit your fixed teardown.sh first, so the rebuild runs a committed version
eval "$(./build.sh)"                  # a fresh stack
curl -s "$APP_URL/version"; echo      # your latest commit
echo "$BUCKET"                        # write it down: G5 needs it
./teardown.sh; echo "exit code: $?"   # ONE run, no errors
./teardown.sh; echo "exit code: $?"   # again: nothing left to delete, exit code 0
```

Then, **the same day**, run **G1 to G6** from [`assessments/gate-rules.md`](../../../assessments/gate-rules.md), Part 2, Gate C, exactly as written there, and paste every command and its output into `phase-0-exit-evidence.md` under Gate C. Replace your 12-digit account ID with `<account-id>` before you paste (the evidence file shows a one-line `sed` for it). Then take the **G7** screenshot. **Tag Editor** is the console page that searches every region for resources by tag: the visual twin of G4. *UI as of 2026-11-17 (from the gate rules; not click-checked):* open **Resource Groups & Tag Editor → Tag Editor**, Regions: *All regions*, Resource types: *All supported resource types*, Tags: key `phase`, value `0` → **Search resources**. It must show no resources. Save the screenshot as `docs/teardown-confirmation.png`.

One G5 check, `describe-volumes` with `status=available`, looks at **every** unattached disk in `us-east-1`, not just the capstone's. If it lists a volume you made outside this course, deal with it (or explain it in your evidence) before calling Gate C passed.

- **Expected result:** `teardown.sh` exits `0` on the first run. The second run deletes nothing (no `terminating` or `deleting` lines) and also exits `0`. Every G-check matches its `expect` line: G4 prints `[]`, G5's `head-bucket` returns a 404, the other G5 and G6 checks print nothing.
- **Verification command:**

```bash
aws resourcegroupstaggingapi get-resources --tag-filters Key=course,Values=aws-devops-platform Key=phase,Values=0 \
  --query 'ResourceTagMappingList[].ResourceARN' --output json        # expect: []
ls docs/teardown-confirmation.png                                     # expect: the file name, no error
```

  If G4 still lists something you've already deleted (often the terminated instance), wait 15 minutes and re-run G4. If it still lists it, G5 and G6 are what count: if they print nothing, you pass. Note the delay in your evidence.
- **Teardown command:** `./teardown.sh` above *is* the teardown.
- **Cost note:** ≈ USD 0.01 for the 20–30 minutes the rebuilt stack exists.

### Lab 6 — Gates A, B and D: evidence, explanations and write-up

- **Region:** none, unless you re-run 0.5's debugging lab (then `us-east-1`).
- **Task:** finish `phase-0-exit-evidence.md` and `docs/writeup.md`, then push the repo.

1. **Gate A:** write your entry diagnostic score, or the modules on your path and the date you passed each Self-check.
2. **Gate B:** for each of 0.1–0.5, paste that module's debugging-lab **"Done when"** commands and their output, plus one sentence per cause saying why it broke. If you didn't keep the output, re-run that debugging lab (its own section 7 has the setup and teardown). 0.5's costs about USD 0.02 if you tear it down within the hour; the others are free.
3. **Gate D:** write **E1**, **E2** and **E3** in your own words, within the word counts the gate rules give, using your capstone as the example. Notes are allowed; copied or AI-written text is not. The questions are in the gate rules and in this module's self-check (section 8).
4. **The write-up** (`docs/writeup.md`, one page): *what I built, what I broke, how I fixed it*. "What I broke" is the real failure from Lab 4 (the error message you copied). "How I fixed it" says how you *found* the cause, which command showed it, before what you changed.
5. **Self-grade or ask a mentor.** The scoring rubric for E1–E3 is in the course repo at `solutions/assessments/phase-0-exit-gate-key.md` (deliberately not linked from the course pages). If you self-grade, quote the sentence that earns each point. Then fill in the Result table.

```bash
cd ~/p0-capstone
git add phase-0-exit-evidence.md docs/
git commit -m "Phase 0 exit evidence and write-up"
git push
```

- **Expected result:** the evidence file has no empty section, the write-up has all three parts, and GitHub has your latest commit.
- **Verification command:**

```bash
cd ~/p0-capstone
ls build.sh teardown.sh phase-0-exit-evidence.md docs/writeup.md docs/teardown-confirmation.png    # expect: all five listed, no error
grep -cE '[0-9]{12}' phase-0-exit-evidence.md                     # expect: 0 (no account IDs left in it)
git status --short | wc -l                                         # expect: 0
[ "$(git rev-parse main)" = "$(git ls-remote origin refs/heads/main | cut -f1)" ] && echo "main matches GitHub"   # expect: main matches GitHub
```

- **Teardown command:** none: these files are the deliverables.
- **Cost note:** USD 0 (≈ USD 0.02 if you re-run 0.5's debugging lab).

## 7. Debugging lab

- **Region:** `us-east-1`.
- **Scenario:** a first-draft teardown script, which looks correct when you read it, fails part-way through a real teardown. Run it again and it gets further, then fails somewhere else. That's expected: fixing one error uncovers the next (as in 0.4). Your job is to make one run of it tear down a fresh stack cleanly, every time.
- **How to create the broken state:** Lab 4. Your stack is half torn down, and `~/p0-capstone/teardown.sh` is the draft. **Don't run `build.sh` while you debug:** it would launch a new instance and hide the problem. In a new terminal, set what you need like this instead:

```bash
cd ~/p0-capstone && export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
BUCKET="p0-capstone-$(aws sts get-caller-identity --query Account --output text)-us-east-1"
VPC_ID="$(aws ec2 describe-vpcs --filters Name=tag:Name,Values=p0-capstone --query 'Vpcs[0].VpcId' --output text)"
```

- **Symptom you will see:** the first run stops with an error naming an AWS error code (copy the whole line). After you fix that, a later run stops with a **different** error code from a different service.
- **Your task:** for each failure:
  1. Read the error: which call failed (`calling the … operation`) and which **error code**?
  2. Find the resource that's in the way, with a describe/list command. Useful ones:

     ```bash
     # the instance, and its state
     aws ec2 describe-instances --filters Name=tag:Name,Values=p0-capstone-ec2 \
       --query 'Reservations[].Instances[].[InstanceId,State.Name]' --output text
     # network interfaces still in the VPC, and what uses them
     aws ec2 describe-network-interfaces --filters Name=vpc-id,Values="$VPC_ID" \
       --query 'NetworkInterfaces[].[NetworkInterfaceId,Status,Description]' --output text
     # how many object versions and delete markers the bucket really holds
     aws s3api list-object-versions --bucket "$BUCKET" \
       --query '{versions: length(Versions || `[]`), markers: length(DeleteMarkers || `[]`)}'
     ```
  3. Explain in one sentence why it was still there, using the concept "Teardown order, and two things that look deleted but aren't".
  4. Fix **the script**, not just the AWS account. In 0.5 you waited and re-ran `vpc-down.sh` by hand, and that was fine for a one-off. A script that only works on the second try fails on every fresh stack, so this time make the script wait (and, if you like, retry) by itself.

  Run `./teardown.sh` again after each fix (it's safe: it skips what's already gone). Commit each fix separately, with a message that says what was wrong.
- **Done when:** a **fresh** stack tears down in **one** run:

```bash
cd ~/p0-capstone
git add teardown.sh && git commit -m "teardown.sh: <what you fixed>"    # if not committed yet
eval "$(./build.sh)" && ./teardown.sh; echo "exit code: $?"
# expect: the build's KEY=VALUE lines, then teardown messages ending in "done", then: exit code: 0
aws ec2 describe-vpcs --filters Name=tag:Name,Values=p0-capstone --query 'Vpcs[].VpcId' --output text     # expect: no output
aws s3api head-bucket --bucket "$BUCKET" 2>&1 | grep -c "Not Found"                                       # expect: 1
```

  (Lab 5 asks for exactly this run again, with the gate's checks after it; you may do both at once.)
- **Teardown:** the "Done when" run *is* the teardown. If you give up part-way, the reference copy cleans up: `bash ~/aws-devops-course/phases/phase-0/06-capstone/solutions/teardown.sh`, then the two checks above.

Now go back to **Lab 5**.

The diagnosis path and model explanations are in `solutions/debugging-lab.md`.

## 8. Self-check

Answers: `solutions/self-check.md`. Questions 1–3 are Gate D's E1–E3: answer them in your own words in your evidence file too.

1. **IAM evaluation.** A request arrives. How does AWS decide allow or deny when there's an allow, an explicit deny, or neither? Give one example from your capstone (hint: every `aws` call in `build.sh` runs as your `p0-admin` user; what allows it, and what could block it?).
2. **A request path through a VPC.** Trace your `curl "$APP_URL/health"` from your computer to orders-api and back: internet gateway, route table, subnet, security group, instance. What would change if the instance were in a private subnet?
3. **Why NAT costs money.** What does a NAT gateway do, what are its two charges, why does it bill when idle, and how did your capstone avoid needing one?
4. After `aws s3 rm "s3://$BUCKET" --recursive`, `aws s3 ls "s3://$BUCKET"` shows nothing, but `delete-bucket` fails. Why? Which command proves a bucket is really empty?
5. `teardown.sh` calls `terminate-instances` and then deletes the security group straight away. What error is likely, and why? What's the fix?
6. You change `orders_api.py`, commit, and run `./build.sh` again. Does `/version` change? Why or why not, and how do you get the new code running?
7. From CloudShell, `curl -m 5 "$APP_URL/health"` exits with code 28 after 5 seconds. What does that tell you about *where* the request was stopped, and how is that different from "connection refused"?
8. This instance has no SSH key and no port 22. How do you find out what happened during its first boot?

## 9. Teardown

Run in this order, from `~/p0-capstone`, with `AWS_PROFILE=p0-admin AWS_REGION=us-east-1`. Each step is safe to run when its resource is already gone.

```bash
cd ~/p0-capstone

# 1. The AWS stack: your fixed script, or the course's reference copy if yours doesn't work yet
./teardown.sh || bash ~/aws-devops-course/phases/phase-0/06-capstone/solutions/teardown.sh

# 2. Anything you re-created for Gate B: run that module's own debugging-lab teardown (0.5: section 7 of 0.5)
```

**Confirm nothing is left:** run **G4, G5 and G6** from [`assessments/gate-rules.md`](../../../assessments/gate-rules.md), Part 2, Gate C, **exactly as written there** (Lab 5 already did this for the gate). Every one must match its `expect` line: G4 prints `[]`, G5's `head-bucket` gives a 404, and every other G5 and G6 command prints nothing. They cover the tagged resources, the VPC, the bucket, NAT gateways, unattached disks, and instances and Elastic IPs in every region.

**Kept on purpose:** the `p0-capstone` repo, locally and on GitHub (it holds your gate evidence), and its SSH key `~/.ssh/p0_capstone_ed25519` with its GitHub entry, while your gate is being checked. Once the gate is passed and you no longer need to push, remove the key the way 0.3's teardown does: GitHub first, then the local files:

```bash
# 1. On GitHub (UI as of 2026-11-18): Settings → SSH and GPG keys → delete the "p0-capstone" key. Then prove it's gone:
ssh -i ~/.ssh/p0_capstone_ed25519 -o IdentitiesOnly=yes -T git@github.com     # expect: Permission denied (publickey)
# 2. The local files and the repo setting that used them
rm ~/.ssh/p0_capstone_ed25519 ~/.ssh/p0_capstone_ed25519.pub
git -C ~/p0-capstone config --unset core.sshCommand
ls ~/.ssh/p0_capstone_ed25519 ~/.ssh/p0_capstone_ed25519.pub 2>&1 | grep -c "No such file"     # expect: 2
```

The repo itself costs nothing; keep it as the record of your gate. If you ever want it gone: on GitHub, the repo's **Settings → Danger Zone → Delete this repository** (UI as of 2026-11-18), then `rm -rf ~/p0-capstone`. Also kept: the 0.0 guardrails (budget and billing alarm). They stay for the whole course.

## 10. Last verified

- **Date:** NOT YET VERIFIED BY A HUMAN. Drafted 2026-12-12. (`lastVerified: null`; only a human who runs every command may set it.)
- **Verified by:** —
- **Region:** `us-east-1`.
- **Versions:** AWS CLI 2.33.14 · bash 5.2.21 · git 2.43.0 · OpenSSH 9.6p1 · local Python 3.12.3 (Lab 1). **On the server:** the Amazon Linux 2023 image ID is resolved from AWS's public SSM parameter at run time, and orders-api runs on the image's own `/usr/bin/python3`, which stays Python 3.9 for the life of AL2023 (https://docs.aws.amazon.com/linux/al2023/ug/python.html); the app uses the standard library only and parses as Python 3.9. **To fill in on the human run:** AMI ID used: ______ · AL2023 release: ______ · server `python3 --version`: ______. Prices in section 4 were checked 2026-12-12 against AWS's price-list feeds; that is a pricing check, not a run of the module.
- **Notes (author dry run, not a verification):** `orders_api.py` was run locally (all three Lab 1 responses). `build.sh`, the draft teardown and the reference `teardown.sh` were run against a local **mock** of AWS (moto 5.2.7), which checks command syntax and script logic, not real AWS behaviour: a second `build.sh` run created nothing and printed the same IDs; the user data decoded to a byte-identical `orders_api.py`; the draft failed with `BucketNotEmpty`; the fixed script removed everything and a fresh build-and-teardown ran clean. The mock terminates instances instantly, so it **cannot** show the draft's first failure (`DependencyViolation`). The mock also ignores the `network-interface` tag specification, so that tag is unverified until the human run (check with `aws ec2 describe-network-interfaces --filters Name=tag:Name,Values=p0-capstone-ec2`). **Not run against real AWS:** all of it. In particular not observed: the exact `DependencyViolation` and `BucketNotEmpty` message texts in the debugging lab, how long termination takes, whether Amazon Linux 2023's console output shows the user-data script's `set -x` lines, the CloudShell timeout, and how quickly the tagging API stops listing deleted resources.
