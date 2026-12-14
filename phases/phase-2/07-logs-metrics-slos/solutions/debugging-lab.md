# Solution · 2.7 debugging lab: "the SLO report says nobody is using the API"

> Not linked from the module. Try it first.

## The cause

A release set `LOG_LEVEL=ERROR` (through `failure_flags`, which overrides the module's `LOG_LEVEL = "INFO"`). The app now prints only `ERROR` lines: 5xx answers. Successful requests are logged at `INFO`, so they're no longer written at all. `sli.sh` measures from the logs, so it sees no `/orders` requests and reports "nothing to measure". Users are fine: the app is serving normally.

## Diagnosis path

**1. Is there traffic? Ask a source that doesn't depend on the app's logs:** the load balancer.

```bash
LB="$(terraform -chdir=infra/envs/dev output -raw alb_arn_suffix)"
aws cloudwatch get-metric-statistics --namespace AWS/ApplicationELB --metric-name RequestCount \
  --dimensions Name=LoadBalancer,Value="$LB" --statistics Sum --period 300 \
  --start-time "$(date -u -d '-15 min' +%FT%TZ)" --end-time "$(date -u +%FT%TZ)" \
  --query 'sort_by(Datapoints,&Timestamp)[].Sum' --output text
#   about 300 per 5 minutes: plenty of traffic
```

**2. Are logs arriving?**

```bash
aws logs tail /ecs/orders-dev --since 15m --format short | tail -5
```

The newest lines are uvicorn's plain-text messages (the new task starting, the old one shutting down after the blue/green switch), and nothing after them: no JSON request lines since the release.

**3. What changed:**

```bash
TD="$(aws ecs describe-services --cluster orders-dev --services orders-api --query 'services[0].taskDefinition' --output text)"
aws ecs describe-task-definition --task-definition "$TD" \
  --query 'taskDefinition.containerDefinitions[0].environment' --output table
#   LOG_LEVEL | ERROR
./scripts/tf_plan.sh dev
#   ~ name = "LOG_LEVEL" ... value = "ERROR" -> "INFO"   (the task definition is replaced)
```

## The fix

A normal release of the same image, without the override:

```bash
LIVE="$(terraform -chdir=infra/envs/dev output -raw image_tag)"
terraform -chdir=infra/envs/dev apply -var "image_tag=$LIVE"
./scripts/approve.sh dev continue
```

Five minutes later, `sli.sh dev 5` counts requests again.

**Why "less logging" wasn't a saving:** section 4 puts all of this module's log ingestion at about USD 0.002. `/health` (the noisy part) is already at `DEBUG`. Turning request logs off saved a fraction of a cent and removed the only per-request record you have, including the SLIs.

**Not fixes:**
- Changing `sli.sh` to use the ALB metrics instead: they can't tell `/orders` from other paths, and they don't measure inside the app. Keep them as the cross-check.
- Changing `LOG_LEVEL` in the console's task definition: drift; the next release would undo it anyway (or not, if someone copies the console revision).

## Model explanation

A release had set `LOG_LEVEL=ERROR`, so successful requests weren't logged and `sli.sh` saw no traffic (the ALB's `RequestCount` showed about 300 requests every 5 minutes, the log group had no request lines since the release, and the running task definition and `tf_plan.sh` showed `LOG_LEVEL = ERROR`); a normal release without the override brought the request lines, and the SLIs, back.
