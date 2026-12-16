# Solution · 2.9 debugging lab: "teardown says clean, the bill says otherwise"

> Not linked from the module. Try it first.

## What was left

`break.sh` allocated one **Elastic IP address** in **`us-west-2`** (Oregon), attached to nothing, tagged only `lab=debug-2-9`. An Elastic IP is a public IPv4 address reserved for your account. AWS charges for every public IPv4 address, in use or idle, at USD 0.005 an hour: USD 0.12 a day, about USD 3.60 a month, for doing nothing.

## Why your tools missed it (two separate reasons)

1. **Wrong region.** `check_tags.py` asks the Resource Groups Tagging API in **one** region: `AWS_REGION`, `us-east-1`. Almost every AWS resource lives in one region, and a `us-east-1` question never sees `us-west-2`.
2. **Not tagged the way the check expects.** `check_tags.py` looks for `course=aws-devops-platform` **and** `env=dev`. Terraform puts those on everything it creates (`default_tags`), but a resource made by hand gets only the tags the person typed, often none. Even in `us-east-1`, this address wouldn't have matched.

`teardown.sh` is right to rely on tags for what *Terraform* made. It can't answer "is anything else billing?". Only direct checks in every region can.

## Diagnosis path

**1. Confirm the tools say clean** (the symptom):

```bash
python3 scripts/check_tags.py dev; echo "exit: $?"      # nothing tagged env=dev left in us-east-1, exit: 0
```

**2. Think about what bills while idle:** running or stopped instances (their disks), Elastic IPs and other public IPv4 addresses, NAT Gateways, unattached volumes, load balancers. Then ask every region directly, with read-only calls. Gate C's T4 is exactly this loop:

```bash
for r in $(aws ec2 describe-regions --query 'Regions[].RegionName' --output text); do
  aws ec2 describe-addresses --region "$r" --query 'Addresses[].PublicIp' --output text | sed "s/^/$r elastic-ip /"
done
# us-west-2 elastic-ip 203.0.113.17    (your address will differ)
```

**3. Look at it before deleting it.** Is it attached to something? Who made it?

```bash
aws ec2 describe-addresses --region us-west-2 \
  --query 'Addresses[].[AllocationId,PublicIp,AssociationId,Tags]' --output json
```

No `AssociationId` means it's attached to nothing. The `lab=debug-2-9` tag says where it came from. In real life, this is where you'd ask in the team chat before releasing an address someone might depend on: once released, you usually can't get the same address back.

**4. Release it, and prove it's gone:**

```bash
aws ec2 release-address --region us-west-2 --allocation-id eipalloc-0123456789abcdef0   # yours
# then the "Done when" loop: no output
```

## Which gate check catches it

**T4**: the all-region loop, which includes `describe-addresses`. You'd have caught it at the gate even without this lab. That's the point of checking directly, everywhere: it finds the leftovers you didn't know to look for.

Cost Explorer would also have shown it, a day later, as a small daily cost with no `env` tag (`env$`), in `us-west-2` if grouped by region. That tells you *that* something is billing, not *what*. The direct check tells you what.

## Model one-sentence explanation

> An untagged Elastic IP in us-west-2 was billing USD 0.005/hour; check_tags.py only asks about resources tagged env=dev in us-east-1, so it couldn't see it, and the all-region describe-addresses loop (T4) found it.

## Why this matters beyond the lab

Leftovers in another region are among the most common surprise bills: someone follows a tutorial whose default region differs, or the console remembers the last region used. The habits that prevent it:

- the all-region check after every teardown;
- a budget alert (0.0) as the safety net;
- in a real organization, a policy that denies unused regions entirely.
