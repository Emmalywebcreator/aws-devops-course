---
phase: "phase-3"
moduleId: "3.5"
title: "Ansible: configuration management for the hosts you can't containerise away"
goal: "Configure two EC2 hosts to run the `aws-devops-platform` container under systemd from one idempotent Ansible playbook with a dynamic AWS inventory, roll a config change across them one at a time, and find and undo a manual change on one host."
timeEstimate: "5-6h"
costEstimate: "<$0.25"
costAssumptions: "us-east-1, on-demand, no free tier assumed, author's unit prices as of 2026-11-17 (not yet checked against AWS pricing pages); if you skip teardown \u2248 $0.78/day"
lastVerified: null
prerequisites: ["0.6", "2.9", "3.1"]
hasDebuggingLab: true
hasTeardown: true
toolsPinned:
  "ansible-core": "2.21.6"
  "ansible-lint": "26.11.0"
  "amazon.aws": "12.1.0"
  "boto3": "1.44.4"
  "terraform": "1.17.2"
  "hashicorp/aws": "6.75.0"
  "aws-cli": "2.34.49"
---

# Phase 3 · Module 3.5 — Ansible: configuration management for the hosts you can't containerise away

## 1. Goal

Configure two EC2 hosts to run the `aws-devops-platform` container under systemd from one idempotent Ansible playbook with a dynamic AWS inventory, roll a config change across them one at a time, and find and undo a manual change on one host.

## 2. Prerequisites

- **Gates:** [Phase 0 exit gate](../../../assessments/gate-rules.md#part-2-the-phase-0-exit-gate-module-06) passed **and the [Phase 2 gate](../../../assessments/phase-2-gate.md) passed** (repo matches [the Phase 2 exit contract](../../phase-2/CONTRACT.md)).
- **Modules:** [3.1 Multi-environment Terraform](../01-multi-env-terraform/module.md): the hosts run the release staging runs, from `infra/envs/staging/release.auto.tfvars` (a `v*` release, kept 30 deep by ECR's lifecycle, 2.5). [3.2 DevSecOps](../02-devsecops/module.md): `security.yml` scans this module's Terraform too.
- **You must already be able to:** SSH to an EC2 instance with a key pair and a security group limited to your IP (Phase 0 module 0.5); write and apply Terraform (Phase 2).
- **Tools:** Python 3.12 venv, Terraform 1.17.2, AWS CLI 2.34.49, an SSH key pair at `~/.ssh/id_ed25519` (create with `ssh-keygen -t ed25519` if needed). Installed in Lab 2: ansible-core **2.21.6**, collection `amazon.aws` **12.1.0**, ansible-lint **26.11.0**.

## 3. Time estimate

**5–6 hours** (Lab 1: 45 min · Lab 2: 45 min · Lab 3: 1.5 h · Lab 4: 45 min · Incident: 1 h · Teardown: 15 min).

## 4. Cost estimate

| Resource | Billed while idle? | Unit price (assumption) | Expected use | Cost |
|---|---|---|---|---|
| 2 × EC2 `t3.micro` (Amazon Linux 2023) | yes | USD 0.0104/hour each | ≤ 6 h | ≤ USD 0.13 |
| 2 × 8 GiB gp3 root volumes | yes | USD 0.08/GB-month | ≤ 6 h | ≤ USD 0.01 |
| 2 × public IPv4 | yes | USD 0.005/hour each | ≤ 6 h | ≤ USD 0.06 |
| ECR data transfer to EC2 (same region) | — | no charge in the same region (assumption) | ~2 × 200 MB | USD 0 |

- **Pricing assumptions:** Region `us-east-1`; on-demand Linux; no free tier assumed (on accounts from 15 July 2025, `t3.micro` is free-tier eligible — see Phase 0 module 0.0). Author's figures as of 2026-11-17, **not yet checked** against https://aws.amazon.com/ec2/pricing/on-demand/, https://aws.amazon.com/ebs/pricing/, https://aws.amazon.com/vpc/pricing/.
- **Total if you follow teardown:** under **USD 0.25**.
- **If you skip teardown: ≈ USD 0.78/day** ((2 × 0.0104 + 2 × 0.005) × 24 = 0.74 + disks 16 × 0.08 / 30 = 0.04).

## 5. Concepts

### Why configuration management, if everything is a container?

Not everything is. Real estates still have VMs: legacy apps, bastion hosts, self-hosted CI runners, databases someone installed by hand, edge devices. Configuring them by SSH-ing in and typing commands produces **snowflakes** — servers that are each slightly different and that nobody can rebuild. **Ansible** describes the desired state of a host (packages, files, services) in YAML and applies it over SSH, **agentless**: nothing to install on the hosts except Python.
Source: https://docs.ansible.com/ansible/latest/getting_started/introduction.html

### Idempotency

Running the same playbook twice should change things **the first time only**. The second run reporting `changed=0` is your proof that the playbook describes a *state*, not a list of commands. A task that always reports `changed` (e.g. `command: docker run …`) is a smell: it can't tell you whether anything drifted.

### Inventory, dynamic

Hard-coding IPs in a file breaks the moment an instance is replaced. The **`amazon.aws.aws_ec2` inventory plugin** asks the EC2 API for instances by **tag** each time you run, and groups them (e.g. every instance with `role=orders-host` lands in group `role_orders_host`).
Source: https://docs.ansible.com/ansible/latest/collections/amazon/aws/aws_ec2_inventory.html

### Templates and handlers

A **template** renders a config file from variables (Jinja2). A **handler** runs only when notified by a task that **changed** something — e.g. "restart the service" only if its unit file or env file actually changed. That's what makes a config rollout safe to re-run.

### `--check --diff`

Dry-run mode: Ansible reports what it *would* change and shows file diffs, without changing anything. On a fleet, it's how you **detect drift** — someone's manual edit shows up as a diff.

### Ansible vs Terraform

**Terraform** creates and destroys infrastructure (instances, security groups). **Ansible** configures what's *inside* a host. This module uses both: Terraform for the two hosts, Ansible for everything on them.

---

## 6. Labs

> **Region:** `us-east-1`.
>
> **Every new terminal** (Phase 2's lines; Terraform and Ansible's `amazon.aws` inventory both use the exported credentials):
>
> ```bash
> cd ~/aws-devops-platform
> export AWS_PROFILE=p0-admin AWS_REGION=us-east-1
> aws login --profile p0-admin          # if your session has expired
> eval "$(aws configure export-credentials --profile p0-admin --format env)"
> ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
> ```
>
> Repo branch: `git switch main && git pull && git switch -c phase3/ansible`. New directories: `infra/ops-hosts/` (Terraform) and `ansible/`. Dev on ECS stays **down**: nothing here needs it. These hosts use your own SSH key (`~/.ssh/id_ed25519`), registered by Terraform as the key pair `orders-ops`, not 0.5's `p0-core-key`: a key pair AWS generates hands you the private key once; importing your own public key means the private key never leaves your computer.

### Lab 1 — Two hosts with Terraform

- **Region:** `us-east-1`
- **Task:** create `infra/ops-hosts/main.tf`:

```hcl
terraform {
  required_version = "~> 1.17.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.73" }
  }
  backend "s3" {
    key          = "labs/ops-hosts/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
    # bucket supplied at init: -backend-config="bucket=tfstate-<account-id>-us-east-1"
  }
}

provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = { course = "aws-devops-platform", phase = "3", env = "ansible-lab", managed_by = "terraform" }
  }
}

variable "my_ip_cidr" { type = string } # your public IP as x.x.x.x/32

data "aws_vpc" "default" { default = true }
variable "ami_id" { type = string } # pinned Amazon Linux 2023 AMI — recorded in terraform.tfvars (see below)

# Your SSH public key, passed in from your shell (TF_VAR_ssh_public_key), not read from a file here:
# CI validates this root on every PR, and the runner has no ~/.ssh.
variable "ssh_public_key" { type = string }

resource "aws_key_pair" "ops" {
  key_name   = "orders-ops"
  public_key = var.ssh_public_key
}

resource "aws_security_group" "ops" {
  name   = "orders-ops-hosts"
  vpc_id = data.aws_vpc.default.id
}
resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.ops.id
  cidr_ipv4         = var.my_ip_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}
resource "aws_vpc_security_group_ingress_rule" "app" {
  security_group_id = aws_security_group.ops.id
  cidr_ipv4         = var.my_ip_cidr
  from_port         = 8000
  to_port           = 8000
  ip_protocol       = "tcp"
}
resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.ops.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_iam_role" "ops" {
  name = "orders-ops-host"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Principal = { Service = "ec2.amazonaws.com" } }]
  })
}
resource "aws_iam_role_policy_attachment" "ecr_read" {
  role       = aws_iam_role.ops.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}
resource "aws_iam_instance_profile" "ops" {
  name = "orders-ops-host"
  role = aws_iam_role.ops.name
}

resource "aws_instance" "host" {
  count                  = 2
  ami                    = var.ami_id
  instance_type          = "t3.micro"
  key_name               = aws_key_pair.ops.key_name
  vpc_security_group_ids = [aws_security_group.ops.id]
  iam_instance_profile   = aws_iam_instance_profile.ops.name
  metadata_options { http_tokens = "required" }
  root_block_device { encrypted = true } # encrypt the disk at rest (3.2's Checkov asks for it; free with the default AWS key)
  tags = { Name = "orders-host-${count.index + 1}", role = "orders-host" }
  # Provider default_tags don't reach the root volume; tag it explicitly so teardown checks can find it.
  volume_tags = { Name = "orders-host-${count.index + 1}", course = "aws-devops-platform", env = "ansible-lab" }
}

output "ami_id" { value = var.ami_id }
output "public_ips" { value = aws_instance.host[*].public_ip }
```

**Pin the AMI.** Look up the current Amazon Linux 2023 image ID **once** and commit it, so every apply uses the same image until you deliberately change it:

```bash
AMI_ID="$(aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
  --query Parameter.Value --output text)"
echo "ami_id = \"$AMI_ID\"" > infra/ops-hosts/terraform.tfvars     # commit this file — it's your pin
cat infra/ops-hosts/terraform.tfvars
```

(The SSM path is a moving "latest" pointer — fine for *finding* an ID, wrong for *building* from. Bumping the pinned ID later replaces both instances; that's expected.)

```bash
terraform fmt infra/ops-hosts                     # 2.4's static job runs fmt -check on every PR
export TF_VAR_ssh_public_key="$(cat ~/.ssh/id_ed25519.pub)"     # your public key (safe to share; the private key stays put)
terraform -chdir=infra/ops-hosts init -backend-config="bucket=tfstate-${ACCOUNT_ID}-us-east-1"
terraform -chdir=infra/ops-hosts apply -var "my_ip_cidr=$(curl -fsS https://checkip.amazonaws.com)/32"
```

Three more things every Terraform root in this repo gets (Phase 2, 3.2):

- commit `infra/ops-hosts/.terraform.lock.hcl` with the code;
- add `infra/ops-hosts` to the `for root in …` validate loop in `terraform.yml`'s `static` job, so every PR checks it (it validates without AWS or your key: that's why the key is a variable);
- run 3.2's IaC scan on it before you push, and fix or suppress each finding with a reason, exactly as in 3.2 Lab 4: `checkov -d infra/ops-hosts --framework terraform --compact --quiet` (in `.venv-security`). Expect findings such as the all-protocol egress rule, no detailed monitoring and no security-group descriptions; reasons like "lab hosts, destroyed the same day" are fine where they're true.

- **Expected result:** `Apply complete!` with two `public_ips`.
- **Verification command:**

```bash
IP1="$(terraform -chdir=infra/ops-hosts output -json public_ips | python3 -c 'import sys,json;print(json.load(sys.stdin)[0])')"
ssh -o StrictHostKeyChecking=accept-new ec2-user@"$IP1" 'cat /etc/os-release | head -2; python3 --version'
# expect: Amazon Linux 2023 and a Python 3.x version
```

- **Teardown command:** `terraform -chdir=infra/ops-hosts destroy -var "my_ip_cidr=$(curl -fsS https://checkip.amazonaws.com)/32"` (at module end; `TF_VAR_ssh_public_key` set as above).
- **Cost note:** ≈ USD 0.033/hour for both hosts.

### Lab 2 — Install Ansible and build a dynamic inventory

- **Region:** `us-east-1`
- **Task:**

```bash
mkdir -p ansible/inventory ansible/group_vars ansible/roles/orders_host/{tasks,handlers,templates}
python3 -m venv .venv-ansible && source .venv-ansible/bin/activate
pip install ansible-core==2.21.6 ansible-lint==26.11.0 boto3==1.44.4 botocore==1.44.4
pip freeze > ansible/requirements.txt          # every package, dependencies included, pinned with == (as 1.1 did)

cat > ansible/requirements.yml <<'EOF'
collections:
  - name: amazon.aws
    version: "12.1.0"
EOF
ansible-galaxy collection install -r ansible/requirements.yml
```

`ansible/ansible.cfg`:

```ini
[defaults]
inventory = inventory/aws_ec2.yml
remote_user = ec2-user
private_key_file = ~/.ssh/id_ed25519
interpreter_python = auto_silent

[ssh_connection]
ssh_args = -o StrictHostKeyChecking=accept-new
```

`ansible/inventory/aws_ec2.yml` (the file name **must** end in `aws_ec2.yml`):

```yaml
plugin: amazon.aws.aws_ec2
regions:
  - us-east-1
filters:
  tag:env: ansible-lab
  instance-state-name: running
keyed_groups:
  - key: tags.role
    prefix: role
    separator: "_"
hostnames:
  - tag:Name
compose:
  ansible_host: public_ip_address
```

`accept-new` trusts a host's SSH key the first time and **refuses** if it later changes — safer than disabling host-key checking.

- **Expected result:** the inventory lists both hosts under one group.
- **Verification command:**

```bash
cd ansible
ansible-inventory --graph
# expect:  @role_orders_host: |--orders-host-1 |--orders-host-2   (group name: role_ + tag value with - → _)
ansible role_orders_host -m ansible.builtin.ping
# expect: two "pong" results
```

(The tag value `orders-host` becomes group `role_orders_host`: Ansible replaces characters that aren't valid in group names, such as `-`, with `_`. ansible-core 2.21 supports target Python 3.9–3.14, so Amazon Linux 2023's system Python 3.9 works — https://docs.ansible.com/ansible/latest/reference_appendices/release_and_maintenance.html.)

- **Teardown command:** `deactivate` (the venv is local and free).
- **Cost note:** USD 0.

### Lab 3 — An idempotent playbook that runs the app

- **Region:** `us-east-1`
- **Task:** create the role `ansible/roles/orders_host/` and a playbook.

`ansible/group_vars/role_orders_host.yml`:

```yaml
aws_region: us-east-1
ecr_registry: "{{ lookup('ansible.builtin.env', 'ECR_REGISTRY') }}"
orders_image: "{{ ecr_registry }}/aws-devops-platform:{{ lookup('ansible.builtin.env', 'ORDERS_TAG') }}"
orders_env:
  LOG_LEVEL: INFO   # APP_VERSION isn't set here: the image reports its own build (baked in at build time, 1.6)
```

`ansible/roles/orders_host/tasks/main.yml`:

```yaml
- name: Docker is installed
  ansible.builtin.dnf:
    name: docker
    state: present

- name: Docker is running and enabled
  ansible.builtin.systemd_service:
    name: docker
    state: started
    enabled: true

- name: Config directory exists
  ansible.builtin.file:
    path: /etc/orders
    state: directory
    mode: "0750"

- name: App environment file
  ansible.builtin.template:
    src: orders.env.j2
    dest: /etc/orders/orders.env
    mode: "0640"
  notify: Restart orders

- name: Systemd unit
  ansible.builtin.template:
    src: orders.service.j2
    dest: /etc/systemd/system/orders.service
    mode: "0644"
  notify:
    - Reload systemd
    - Restart orders

- name: Orders service is running and enabled
  ansible.builtin.systemd_service:
    name: orders
    state: started
    enabled: true
```

`ansible/roles/orders_host/handlers/main.yml`:

```yaml
- name: Reload systemd
  ansible.builtin.systemd_service:
    daemon_reload: true

- name: Restart orders
  ansible.builtin.systemd_service:
    name: orders
    state: restarted
```

`ansible/roles/orders_host/templates/orders.env.j2`:

```jinja
# Managed by Ansible — manual edits will be overwritten
{% for k, v in orders_env.items() %}
{{ k }}={{ v }}
{% endfor %}
```

`ansible/roles/orders_host/templates/orders.service.j2`:

```ini
# Managed by Ansible — manual edits will be overwritten
[Unit]
Description=orders-api container
After=docker.service
Requires=docker.service

[Service]
Restart=always
RestartSec=5
ExecStartPre=-/usr/bin/docker rm -f orders
ExecStartPre=/bin/sh -c 'aws ecr get-login-password --region {{ aws_region }} | docker login --username AWS --password-stdin {{ ecr_registry }}'
ExecStart=/usr/bin/docker run --rm --name orders -p 8000:8000 --env-file /etc/orders/orders.env {{ orders_image }}
ExecStop=/usr/bin/docker stop orders

[Install]
WantedBy=multi-user.target
```

`ansible/site.yml`:

```yaml
- name: Orders hosts
  hosts: role_orders_host
  become: true
  serial: 1            # one host at a time — the other keeps serving
  roles:
    - orders_host
```

Run it (Amazon Linux 2023 ships the AWS CLI, which the unit uses to log in to ECR with the instance role — no keys on the host):

```bash
cd ansible
export ECR_REGISTRY="${ACCOUNT_ID}.dkr.ecr.us-east-1.amazonaws.com"
export ORDERS_TAG="$(sed -E 's/.*"(.*)".*/\1/' ../infra/envs/staging/release.auto.tfvars)"; echo "$ORDERS_TAG"   # a v… release, not ''
ansible-lint site.yml roles/
ansible-playbook site.yml
ansible-playbook site.yml          # second run
```

- **Expected result:** first run: several `changed`; **second run: `changed=0` on both hosts** in the `PLAY RECAP`. `ansible-lint` passes.
- **Verification command:**

```bash
for ip in $(terraform -chdir=../infra/ops-hosts output -json public_ips | python3 -c 'import sys,json;print(" ".join(json.load(sys.stdin)))'); do
  curl -fsS "http://$ip:8000/health"; echo; curl -fsS "http://$ip:8000/version"; echo
done
# expect for each host: {"status":"ok"} and {"version":"sha-…"}: the build that release was cut from
ansible-playbook site.yml | grep -E 'changed=[1-9]' && echo "NOT idempotent" || echo "idempotent"
# expect: idempotent
```

- **Teardown command:** section 9 (destroying the hosts removes everything Ansible configured).
- **Cost note:** USD 0 extra.

### Lab 4 — Roll a config change safely

- **Region:** `us-east-1`
- **Task:** change `LOG_LEVEL: INFO` → `LOG_LEVEL: WARNING` in `group_vars/role_orders_host.yml`.

```bash
ansible-playbook site.yml --check --diff       # preview: the env file diff on each host, nothing changed yet
ansible-playbook site.yml                      # apply, one host at a time (serial: 1)
```

- **Expected result:** `--check --diff` shows a `-LOG_LEVEL=INFO` / `+LOG_LEVEL=WARNING` diff per host and changes nothing. The real run changes the env file and runs **only** the `Restart orders` handler (not `Reload systemd` — the unit didn't change), host 1 then host 2.
- **Verification command:**

```bash
ansible role_orders_host -b -m ansible.builtin.command -a 'grep LOG_LEVEL /etc/orders/orders.env'
# expect: LOG_LEVEL=WARNING on both
ansible role_orders_host -b -m ansible.builtin.command -a 'systemctl show orders -p ActiveEnterTimestamp'
# expect: a timestamp from just now on both (restarted once)
ansible-playbook site.yml --check --diff | grep -c '^+' ; # expect: 0 (no further changes)
```

- **Teardown command:** none (keep `WARNING` or revert and re-run — your choice; commit whichever you keep).
- **Cost note:** USD 0 extra.

## 7. Debugging lab (incident)

- **Scenario — the page you get:**

> 🚨 **#ops — 02:47 — your check loop from Lab 3: `orders-host-2` `:8000/health` connection refused, on and off.** (These hosts have no alarms: 2.8's alarms watch ECS.) `orders-host-1` is fine. In #ops at 02:10: *"host-2 was using a lot of memory, I capped the container. Should be fine now 👍"*. **You're on call: find what changed on host-2, restore it, and make sure it can't silently drift again.**

- **How to create the broken state** (from your `ansible/` directory, venv active, Lab 3 done):

```bash
export COURSE=<path to your clone of this course repo>
bash "$COURSE/phases/phase-3/05-ansible/labs/incident-drift/break.sh"
```

- **Symptom you will see:** `curl http://<host-2-ip>:8000/health` fails or succeeds only intermittently; host-1 is fine.
- **Your task:** diagnose **from your laptop with Ansible** (ad-hoc `command`/`shell` with `systemctl status orders`, `journalctl -u orders --since -30min`, `docker inspect`, and `ansible-playbook site.yml --check --diff --limit orders-host-2`). Fix it **with the playbook**, not by SSH-ing in. Write a 3-line incident note and one prevention.
- **Done when:**

```bash
ansible-playbook site.yml --check --diff --limit orders-host-2 | grep -E 'changed=0'   # no drift left
curl -fsS "http://<host-2-ip>:8000/health"                                            # {"status":"ok"}
ansible orders-host-2 -b -m ansible.builtin.command -a 'systemctl show orders -p NRestarts'
# expect: NRestarts stays the same if you run it twice a minute apart
```

- **Teardown:** none beyond section 9.

Diagnosis path: `solutions/incident.md`.

## 8. Self-check

Answers: `solutions/self-check.md`.

1. Why would a team still need Ansible when the main app runs on ECS/EKS? Give two concrete cases.
2. Run the playbook twice and show the recap that proves idempotency. Why is `changed=0` on the second run the important result?
3. In Lab 4, why did `Restart orders` run but `Reload systemd` didn't?
4. What does `serial: 1` protect you from? What's the trade-off?
5. How does the dynamic inventory decide which hosts are in `role_orders_host`? What happens when an instance is replaced?
6. How does the container on each host pull from your private ECR without any access keys on the host?
7. Where does Terraform end and Ansible begin in this module, and why not do everything in one tool?

## 9. Teardown

```bash
export AWS_REGION=us-east-1
export TF_VAR_ssh_public_key="$(cat ~/.ssh/id_ed25519.pub)"            # destroy needs every variable too
terraform -chdir=infra/ops-hosts destroy -var "my_ip_cidr=$(curl -fsS https://checkip.amazonaws.com)/32"
deactivate 2>/dev/null || true
python3 scripts/check_tags.py ansible-lab; echo "exit: $?"            # expect: … nothing tagged env=ansible-lab left …, exit: 0
                                                                       # (the tag list lags behind deletes: if it lists something, wait a minute and re-run)
```

**Confirm nothing is left:**

```bash
aws ec2 describe-instances --filters Name=tag:env,Values=ansible-lab Name=instance-state-name,Values=pending,running,stopping,stopped \
  --query 'Reservations[].Instances[].InstanceId' --output text         # expect: no output
aws ec2 describe-volumes --filters Name=tag:env,Values=ansible-lab --query 'Volumes[].VolumeId' --output text
                                                                        # expect: no output (root volumes carry volume_tags)
aws ec2 describe-volumes --filters Name=status,Values=available --query 'Volumes[].VolumeId' --output text
                                                                        # expect: no output (no detached disks of any kind)
aws ec2 describe-key-pairs --key-names orders-ops 2>&1 | grep -q InvalidKeyPair.NotFound && echo "key pair gone"
aws iam get-role --role-name orders-ops-host 2>&1 | grep -q NoSuchEntity && echo "role gone"
                                                                        # expect: key pair gone · role gone
```

Remove the hosts from your `~/.ssh/known_hosts` (`ssh-keygen -R <ip>` for each) — a new instance may later reuse an IP with a different host key, and `accept-new` will rightly refuse it.

Merge `phase3/ansible` with `ansible/` and `infra/ops-hosts/` (never commit `.venv-ansible/`; merge commit, delete the branch; UI as of 2026-12-16).

## 10. Last verified

- **Date:** NOT YET VERIFIED — drafted 2026-11-17; updated 2026-12-16 against the finished Phase 2 (session 23: image from staging's release, credentials, pins, frozen requirements, encrypted root disk, `fmt`). The Lab 1 HCL passes `terraform fmt -check` (1.17.2); Checkov wasn't run on it.
- **Verified by:** —
- **Region:** `us-east-1`
- **Versions:** ansible-core 2.21.6 (controller Python 3.12; 2.22 requires Python ≥ 3.13) · ansible-lint 26.11.0 · amazon.aws 12.1.0 · boto3/botocore 1.44.4 · Terraform 1.17.2 · `hashicorp/aws` 6.75.0 · AWS CLI 2.34.49 · AMI: Amazon Linux 2023, ID pinned in `infra/ops-hosts/terraform.tfvars` (looked up once via SSM)
- **Notes:** versions read from PyPI and Ansible Galaxy on 2026-11-17. No command run against AWS. Target-Python support and inventory group naming confirmed by the qa agent on 2026-11-17.
