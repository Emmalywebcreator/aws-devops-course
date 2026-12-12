# Solution · 0.6 debugging lab: "the teardown fails part-way"

> Not linked from the module. Try it first.

The draft (`labs/teardown-draft/teardown.sh`) has **two** bugs. You meet them one at a time, because the script stops at the first failure (`set -e`).

## Failure 1: `DependencyViolation` deleting the security group

**What you see** (the exact wording may differ slightly; the error code is what matters):

```text
teardown: terminating i-0…
teardown: deleting security group sg-0…
An error occurred (DependencyViolation) when calling the DeleteSecurityGroup operation: resource sg-0… has a dependent object
```

**Finding the cause:**

```bash
aws ec2 describe-instances --filters Name=tag:Name,Values=p0-capstone-ec2 \
  --query 'Reservations[].Instances[].[InstanceId,State.Name]' --output text
# i-0…   shutting-down        ← not "terminated" yet
VPC_ID="$(aws ec2 describe-vpcs --filters Name=tag:Name,Values=p0-capstone --query 'Vpcs[0].VpcId' --output text)"
aws ec2 describe-network-interfaces --filters Name=vpc-id,Values="$VPC_ID" \
  --query 'NetworkInterfaces[].[NetworkInterfaceId,Status,Groups[0].GroupId]' --output text
# eni-0…   in-use   sg-0…      ← the instance's network interface still uses the security group
```

**Why:** `terminate-instances` only **starts** termination and returns immediately. For a minute or so the instance is `shutting-down`, and its network interface still exists, in the subnet, with the security group attached. A security group (or subnet) that's still in use can't be deleted. Sources: https://docs.aws.amazon.com/AWSEC2/latest/APIReference/API_DeleteSecurityGroup.html ("fails with DependencyViolation" while the group is associated with an instance or network interface) and https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-instance-lifecycle.html

**Why running it again "works":** by the second run the instance has usually finished terminating, so the delete succeeds. That's luck and timing, not a fix: the next fresh stack fails the same way.

**Fix:** wait for the state you need before going on:

```bash
aws ec2 terminate-instances --instance-ids $IDS >/dev/null
aws ec2 wait instance-terminated --instance-ids $IDS
```

Also add `shutting-down` to the instance lookup's states, so a re-run during termination still finds the instance and waits for it. Even after `terminated`, AWS can take a few more seconds to release the network interface, so the reference solution also retries the security-group, subnet, gateway and VPC deletes a few times (the `retry` helper, as in 0.5's `vpc-down.sh`).

## Failure 2: `BucketNotEmpty` deleting the bucket

**What you see:**

```text
teardown: emptying and deleting bucket p0-capstone-<account-id>-us-east-1
An error occurred (BucketNotEmpty) when calling the DeleteBucket operation: The bucket you tried to delete is not empty. You must delete all versions in the bucket.
```

**Finding the cause:**

```bash
aws s3 ls "s3://$BUCKET" --recursive                 # nothing: it LOOKS empty
aws s3api list-object-versions --bucket "$BUCKET" \
  --query '{versions: length(Versions || `[]`), markers: length(DeleteMarkers || `[]`)}'
# {"versions": 3, "markers": 1}                      ← one version per build.sh run, plus the marker "rm" just added
```

**Why:** `build.sh` turns **versioning** on and writes `build-logs/latest.log` on every run, so the bucket keeps one version per run. With versioning on, `aws s3 rm` doesn't delete anything: it adds a **delete marker** that hides the object. The versions underneath are still stored (and still billed), and a bucket can only be deleted when it holds no versions and no delete markers at all. Sources: https://docs.aws.amazon.com/AmazonS3/latest/API/API_DeleteBucket.html (all objects, "including all object versions and delete markers", must be deleted first), https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html and https://docs.aws.amazon.com/AmazonS3/latest/userguide/empty-bucket.html

**Fix:** delete every version and every delete marker by its version ID, then the bucket:

```bash
for what in Versions DeleteMarkers; do
  aws s3api list-object-versions --bucket "$BUCKET" --query "$what[].[Key,VersionId]" --output text |
  while read -r key vid; do
    [ -z "$key" ] || [ "$key" = "None" ] && continue
    aws s3api delete-object --bucket "$BUCKET" --key "$key" --version-id "$vid" >/dev/null
  done
done
aws s3api delete-bucket --bucket "$BUCKET"
```

(Deleting a *specific version* removes it for good; that's the difference from a plain delete. Reading `key version-id` pairs with `read` is safe here because `build.sh` never writes keys with spaces.)

The full fixed script is `solutions/teardown.sh`; the fixes are marked `FIX 1` and `FIX 2`.

## Model explanation (one sentence per cause)

1. The script deleted the security group while the instance was still `shutting-down`, so its network interface still used the group (DependencyViolation); `describe-instances` showed the state and `describe-network-interfaces` showed the interface. Fix: `aws ec2 wait instance-terminated` before touching the network.
2. The bucket has versioning on, so `aws s3 rm --recursive` only added delete markers and the old versions kept the bucket non-empty (BucketNotEmpty); `list-object-versions` showed them. Fix: delete every version and delete marker by version ID.

## Why the order of the two failures is what it is

The draft deletes the network before the bucket, so the security-group failure always comes first and hides the bucket bug. Only once failure 1 is fixed does the script get far enough to show failure 2. That's the same pattern as 0.4's debugging lab: fixing one error uncovers the next one.
