# Self-check answers · 0.6 Capstone mini-project + Phase 0 gate

> Not linked from the module. Questions 1–3 are the gate's E1–E3; the full scoring rubric and model answers are in `solutions/assessments/phase-0-exit-gate-key.md`. The short answers below are for checking yourself, not for pasting into your evidence file: the gate wants your own words.

**1. IAM evaluation.** Everything starts as **denied** (implicit deny). If any policy that applies **allows** the action and none denies it, it's allowed. An **explicit deny** in any policy wins over every allow. Capstone example: `AdministratorAccess` allows your user `ec2:RunInstances`, so `build.sh` can launch the instance; if you also attached a policy denying `s3:DeleteBucket`, `teardown.sh` would fail to delete the logs bucket even though `s3:*` is allowed. Source: https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic.html

**2. Request path.** `curl` sends to the instance's **public IPv4**, which belongs to AWS. The VPC's **internet gateway** translates it to the instance's private `10.60.1.x` address. The packet can get in and the reply can get out because the subnet's **route table** has `0.0.0.0/0 → igw-…`: that route is what makes the subnet public. The **security group** allows TCP 8000 from your `/32` only, so your request is let in; it's **stateful**, so the reply goes out without an outbound rule. systemd's **orders-api** answers on port 8000 and the reply goes back the same way. **Private subnet:** no route to the internet gateway and no public address, so nothing on the internet could reach it; to reach *out* (for updates) it would need a NAT gateway in a public subnet.

**3. NAT.** A NAT gateway lets instances in a **private** subnet start connections **out** to the internet while staying unreachable from it. Two charges: **per hour** it exists (about USD 0.045/h in `us-east-1`) and **per GB** it processes (about USD 0.045/GB), plus its Elastic IP. It bills hourly **even with no traffic**, because you pay for it to exist until you delete it. The capstone avoided it by putting the one instance in a **public** subnet with its own public address, protected by a security group that only allows your IP: nothing needed outbound access from a private subnet.

**4. Versioned bucket.** Versioning is on, so `aws s3 rm` only added **delete markers**; every old version is still stored, and `delete-bucket` refuses (`BucketNotEmpty`) until every version and delete marker is gone. Proof that a bucket is really empty: both counts below must be `0`.

```bash
aws s3api list-object-versions --bucket "$BUCKET" \
  --query '{versions: length(Versions || `[]`), markers: length(DeleteMarkers || `[]`)}'
```

**5. Terminate, then delete straight away.** `DependencyViolation`: `terminate-instances` only *starts* termination; while the instance is `shutting-down`, its network interface still uses the security group (and sits in the subnet). Fix: `aws ec2 wait instance-terminated --instance-ids …` before deleting anything in the network (and, to be safe, retry the network deletes a few times).

**6. Changing the app.** No. User data runs only on the instance's **first boot**, and `build.sh` reuses the existing instance, so the server keeps the old code and `/version` still shows the old commit. To run the new code: `./teardown.sh`, then `./build.sh` (a new instance, a new first boot, the new commit in `/version`).

**7. Exit code 28.** A **timeout**: the packets were silently dropped and no answer ever came. In the capstone that's the security group, which drops anything not from your `/32`. "Connection refused" would mean the packets *reached* the instance and nothing was listening on that port (0.2), so a refusal proves the network path is open; a timeout points at a firewall or routing problem.

**8. No SSH.** Ask EC2 for the instance's console output: `aws ec2 get-console-output --instance-id "$INSTANCE_ID" --latest --output text`. It shows what the server printed while starting, including the user-data script's lines (the script runs with `set -x`, so each command is echoed). If the app didn't start, look there first; then fix `build.sh` and rebuild (`./teardown.sh && ./build.sh`).
