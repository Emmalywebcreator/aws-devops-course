# Solution · 2.8 debugging lab: "the alarm that cries wolf"

> Not linked from the module. Try it first.

## The cause

The "clean-up" changed one line of `infra/modules/monitoring/main.tf`:

```hcl
  target_groups = [var.target_group_arn_suffix, var.alternate_target_group_arn_suffix]
```

became, for example:

```hcl
  target_groups = [var.target_group_arn_suffix, var.target_group_arn_suffix] # simplified
```

Both of the alarm's metrics now point at **one** target group, and it's the one users are **not** on (`break.sh` picked whichever was idle). An idle target group has no registered targets, so `HealthyHostCount` has no data for it: `FILL` turns that into 0, below the threshold of 1 (and with no data at all, missing data counts as breaching). Result: `ALARM`, while users are fine.

The teammate's reasoning was understandable: on the dashboard, one line is always flat. But which one is flat changes with every blue/green release (2.6): ECS moves users to the other target group each time.

## Diagnosis path

**1. Are users affected?** No, from two sources:

```bash
curl -s "http://$ALB/health"                      # {"status":"ok"}
aws cloudwatch describe-alarms --alarm-names orders-dev-5xx --query 'MetricAlarms[0].StateValue' --output text   # OK
```

and `traffic.sh` counts only `200`/`201`. The dashboard's "healthy tasks" graph shows one target group at 1.

**2. Which target group are users on, and what does the alarm watch?**

```bash
LB="$(aws elbv2 describe-load-balancers --names orders-dev-alb --query 'LoadBalancers[0].LoadBalancerArn' --output text)"
LISTENER="$(aws elbv2 describe-listeners --load-balancer-arn "$LB" --query 'Listeners[?Port==`80`].ListenerArn' --output text)"
aws elbv2 describe-rules --listener-arn "$LISTENER" \
  --query 'Rules[?!IsDefault].Actions[].ForwardConfig.TargetGroups[].[TargetGroupArn,Weight]' --output text
#   …targetgroup/orders-dev-tg/…       0
#   …targetgroup/orders-dev-tg-alt/…   100     <- users are here (in this example)
aws cloudwatch describe-alarms --alarm-names orders-dev-no-healthy-targets \
  --query 'MetricAlarms[0].Metrics[].MetricStat.Metric.Dimensions[?Name==`TargetGroup`].Value' --output text
#   targetgroup/orders-dev-tg/…   targetgroup/orders-dev-tg/…   <- the same one, twice, and not the live one
```

**3. What changed in the code?**

```bash
git diff main -- infra/modules/monitoring
#   -  target_groups = [var.target_group_arn_suffix, var.alternate_target_group_arn_suffix]
#   +  target_groups = [var.target_group_arn_suffix, var.target_group_arn_suffix] # simplified
```

## The fix

Restore the line, so the alarm watches **both** target groups, and apply:

```bash
git checkout main -- infra/modules/monitoring/main.tf
LIVE="$(terraform -chdir=infra/envs/dev output -raw image_tag)"
terraform -chdir=infra/envs/dev apply -var "image_tag=$LIVE"     # 1 to change: the alarm's metric queries
```

A few minutes later, an `OK` email.

**Not a fix:** pointing both metrics at the target group users are on *now*. It clears the alarm today. At the next release, users move to the other group, the watched group goes empty, and the false alarms start again. The tempting next step, setting missing data to `notBreaching` to "stop the noise", is worse: then the alarm stays `OK` during a real outage. Watching both groups is the only setting that's right before **and** after every release.

## Model explanation

The alarm watched only one target group, the idle one, after a "simplification" (`git diff` showed the changed `target_groups` line, and `describe-alarms` showed the same target group twice while `describe-rules` showed users on the other); restoring both target groups made the alarm correct before and after every blue/green release.
