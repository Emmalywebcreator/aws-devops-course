# Solution · 2.1 debugging lab: "the service is running, but the load balancer says no"

> Not linked from the module. Try it first.

## The cause

The teammate removed the only inbound rule on `orders-byhand-app-sg`: **TCP 8000 from `orders-byhand-alb-sg`**. The tasks are still running and still registered, but the load balancer's health checks (and its forwarded requests) to port 8000 are now silently dropped by the security group. Health checks time out, targets turn `unhealthy`, and the load balancer has nothing healthy to send traffic to.

## Diagnosis path

**1. Ask the target group:**

```bash
aws elbv2 describe-target-health --target-group-arn "$TG_ARN" \
  --query 'TargetHealthDescriptions[].[Target.Id,TargetHealth.State,TargetHealth.Reason,TargetHealth.Description]' --output text
# 10.20.x.y  unhealthy  Target.Timeout  Request timed out
```

`Target.Timeout`: the health check got no answer at all. A refused connection or a wrong path would look different (for example `Target.ResponseCodeMismatch` for a `404`). A timeout means packets are being dropped (0.2), and on AWS the usual cause is a security group.

**2. Look at the firewall in front of the tasks:**

```bash
aws ec2 describe-security-groups --group-ids "$APP_SG" --query 'SecurityGroups[0].IpPermissions' --output json
# []
```

No inbound rules at all: nothing may reach port 8000, including the load balancer.

**3. Why the service keeps replacing tasks:**

```bash
aws ecs describe-services --cluster orders-byhand --services orders-api --query 'services[0].events[0:5].message' --output text
# … (task …) failed ELB health checks in (target-group …)
# … has stopped 1 running tasks …  … has started 1 tasks …
```

A service with a load balancer treats failed load-balancer health checks as a sick task: it stops it and starts a new one. The new one is behind the same security group, fails the same way, and the cycle repeats. Replacing tasks can't fix a network rule.

**About the status code:** with no healthy target, an ALB normally answers `503`. But when *all* targets are unhealthy, an ALB "fails open": it sends requests to all of them anyway, hoping one works. Here they're dropped by the security group, so the ALB gives up waiting and answers `504` (Gateway Timeout). Which one you see depends on timing (a target being replaced, or none registered at that moment, gives `503`). Either way, it isn't the app: the target health and the security group are where the answer is.

Source: https://docs.aws.amazon.com/elasticloadbalancing/latest/application/target-group-health-checks.html (fail-open when all targets are unhealthy) and https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-troubleshooting.html (504: the load balancer couldn't connect to the target within its connection timeout)

## The fix: one command

Put the rule back: TCP 8000 from the load balancer's security group (not from `0.0.0.0/0`, which would open the tasks to the internet):

```bash
aws ec2 authorize-security-group-ingress --group-id "$APP_SG" \
  --ip-permissions "IpProtocol=tcp,FromPort=8000,ToPort=8000,UserIdGroupPairs=[{GroupId=$ALB_SG}]"
```

Within a minute or two health checks pass, the service stops replacing tasks (`services-stable` returns), and `curl …/health` gives `200`.

## Model explanation

The app security group had lost its only inbound rule (TCP 8000 from the ALB's security group), so the load balancer's health checks timed out (`describe-target-health` showed `Target.Timeout`, and `describe-security-groups` showed no inbound rules); re-adding that one rule made the targets healthy and the site answer `200`.
