# Solution · 2.8 incident drill: "nobody can serve users"

> Not linked from the module. Write your own report first.

## What `break.sh` did

It deleted the inbound rule of the tasks' security group `orders-dev-app-sg`: the rule that lets the load balancer (`orders-dev-alb-sg`) reach the tasks on port 8000. That's a change anyone could make in the console while tidying up: nothing on the rule says why it's there. Nothing else changed: no release, no code.

## What happens, in order

1. The load balancer's health checks to `/health` stop getting through. A security group drops traffic it doesn't allow without answering, so each check **times out**. After 3 failed checks in a row, 30 s apart (Terraform's defaults for `aws_lb_target_group`: about 90 seconds), the task is `unhealthy`, reason `Target.Timeout`.
2. With every target unhealthy, the load balancer **fails open**: it keeps sending requests to the unhealthy task anyway, in case it can answer. It can't. After 10 seconds the load balancer gives up and answers **504**. `traffic.sh` gives up sooner, after 5 seconds, and counts `000`. When the client gives up first, the load balancer records a **460**, not a 5xx. So at this stage `orders-dev-5xx` may see only a few errors.
3. ECS sees the task failing its load balancer health checks and **replaces it**. The new task can't be reached either, so it's replaced too, again and again. While no task is registered, the load balancer answers **503** at once.
4. `HealthyHostCount` drops to 0, then has no data (no registered targets): `orders-dev-no-healthy-targets` → `ALARM`. The 503s (and any 504s) count as ELB 5xx: once there are 5 or more a minute for 2 of 3 minutes, `orders-dev-5xx` → `ALARM`. How soon depends on how long the tasks spend unregistered, which is why the module says "usually". The app's own 5xx stay at 0, so 2.6's deploy alarm stays quiet, correctly: this isn't a release.

Sources: target health reason codes, fail-open https://docs.aws.amazon.com/elasticloadbalancing/latest/application/target-group-health-checks.html · the thresholds this course's target groups use (Terraform's defaults: interval 30 s, unhealthy after 3 failures, healthy after 3 successes), https://registry.terraform.io/providers/hashicorp/aws/6.75.0/docs/resources/lb_target_group · 503, 504 and 460, https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-troubleshooting.html · ECS replacing tasks that fail health checks, https://docs.aws.amazon.com/AmazonECS/latest/developerguide/service-event-messages-list.html

## Diagnosis, following the runbook

**Are users affected?** Yes: `curl` gets `000` (timeout) or `503`/`504`.

**Did we change something?** No: the last Deploy run is hours old, and `describe-services` shows one deployment, `PRIMARY` / `COMPLETED`. Rolling back wouldn't help.

**Alarm section: who answered with the error?** `HTTPCode_ELB_5XX_Count` > 0, `HTTPCode_Target_5XX_Count` = 0: the load balancer can't get an answer from a task. Go to "no healthy targets":

```text
orders-dev-tg:
10.0.1.37   unhealthy   Target.Timeout          (or draining, or nothing: tasks are being replaced)
orders-dev-tg-alt:
(nothing)
(service orders-api) (task 4c1d…) failed ELB health checks in (target-group …orders-dev-tg/…)
(service orders-api) has started 1 tasks: (task 9b7e…).
```

`Target.Timeout` → the runbook's table: "can't reach the task at all (network, security groups)" → step 3:

```text
$ ./scripts/tf_plan.sh dev
...
  # module.ecs_service.aws_vpc_security_group_ingress_rule.app_from_alb will be created
  + resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
      + from_port                    = 8000
      + referenced_security_group_id = "sg-…"   (orders-dev-alb-sg)
      ...
Plan: 1 to add, 0 to change, 0 to destroy.
```

Terraform's state says the rule exists; AWS says it doesn't: **drift**. The code didn't change, so someone (or something) deleted it by hand.

## The fix

```bash
LIVE="$(terraform -chdir=infra/envs/dev output -raw image_tag)"
terraform -chdir=infra/envs/dev apply -var "image_tag=$LIVE"     # Plan: 1 to add: the rule. No release, no approval.
```

The next task ECS starts passes its health checks: 3 passing checks 30 s apart, so about 90 seconds after it starts. The alarms go back to `OK` a few minutes later. `tf_plan.sh` exits 0.

**Why not the console:** re-adding the rule by hand would work, but it's a second hand-made change: you'd have to get it exactly right (port, source group), and nothing would prove it matches the code. `apply` restores exactly what the code says, and the plan you read first is the record of what changed.

## Example report

```markdown
# Incident: dev's API unreachable for 21 minutes (all requests failed)

**Date:** 2026-12-15 · **Environment:** dev · **Written by:** <you> · **Status:** resolved

## Summary
From 10:02 to 10:23 UTC every request to dev's API failed with a timeout, 503 or 504. A security group rule that
lets the load balancer reach the tasks had been deleted by hand. Running terraform apply recreated it.

## Impact
- **Who/what was affected:** every request to dev (/orders, /health, /version)
- **How bad:** 100% of requests failed (traffic.sh: 0 x 200 during the outage; 000, 503, 504)
- **Duration:** 10:02 to 10:23 UTC = 21 minutes

## Timeline (UTC)
| Time | What happened |
|---|---|
| 10:02 | Inbound rule on orders-dev-app-sg deleted by hand (break.sh) |
| 10:06 | ALARM: orders-dev-no-healthy-targets (email) |
| 10:07 | ALARM: orders-dev-5xx (email); curl to /orders: 000 and 503 |
| 10:09 | No deployment in progress; last release 3 h ago: not a release |
| 10:11 | 5xx are from the load balancer, none from the app |
| 10:13 | Target health: unhealthy, Target.Timeout; ECS replacing tasks that fail health checks |
| 10:15 | tf_plan.sh: aws_vpc_security_group_ingress_rule.app_from_alb will be created (drift) |
| 10:16 | terraform apply: rule recreated |
| 10:19 | New task healthy; curl 200 |
| 10:23 | OK: both alarms (emails) |

**Time to detect:** 4 min · **Time to fix:** 17 min (alarm to OK)

## Root cause
The only rule that lets the load balancer reach the tasks could be deleted by hand in the console, and nothing
stopped or flagged the change. Without it, every health check and request timed out, ECS replaced the tasks
again and again, and no task could serve users. The daily drift check (2.4) would have reported the
difference, but only at its next run, hours later.

## What went well / what didn't
- Went well: both alarms fired within 5 minutes; the runbook's three questions led straight to the cause.
- Went well: the fix was one reviewed terraform apply, with no guessing.
- Didn't: nobody knew a hand-made change had happened; only Terraform's plan revealed it.

## Actions
| Action | Why | Owner | Done? |
|---|---|---|---|
| Admins change dev only through pull requests; console access for day-to-day work is read-only | removes the way the change was made | <name> | no |
| Run the drift check after hours too, or on a shorter schedule | finds hand-made changes sooner | <name> | no |
| Add a description to the rule in code ("ALB to tasks: removing it takes dev down") | tells the next person why it exists | <name> | no |
```

## Model explanation

A security group rule that lets the load balancer reach the tasks was deleted by hand, so health checks timed out (`Target.Timeout`), ECS kept replacing the tasks and users got timeouts, 503s and 504s; `tf_plan.sh` showed the missing rule as drift, and `terraform apply` put it back.
