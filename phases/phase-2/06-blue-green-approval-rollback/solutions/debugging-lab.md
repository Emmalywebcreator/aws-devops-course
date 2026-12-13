# Solution · 2.6 debugging lab: "a bad release went live, and nothing rolled it back"

> Not linked from the module. Try it first.

## The cause

The deploy alarm `orders-dev-deploy-5xx` was edited by hand to watch another load balancer (`LoadBalancer = app/orders-dev-alb-old/…`). That load balancer doesn't exist, so the alarm had no data (`INSUFFICIENT_DATA`, or `OK` because missing data counts as "not breaching"). It never fired, so the ECS service never got its rollback signal, and the broken release (`ERROR_RATE=0.5`) finished its bake and went live.

## Diagnosis path

**1. Protect users first.** Put the good version back, as a normal release: same image, no flags. **Read the plan before you apply it:**

```bash
LIVE="$(terraform -chdir=infra/envs/dev output -raw image_tag)"
terraform -chdir=infra/envs/dev plan -var "image_tag=$LIVE"
#   # module.ecs_service.aws_cloudwatch_metric_alarm.deploy_errors will be updated in-place
#       ~ dimensions = {
#           ~ "LoadBalancer" = "app/orders-dev-alb-old/0123456789abcdef" -> "app/orders-dev-alb/…"
#   # module.ecs_service.aws_ecs_task_definition.app must be replaced    (ERROR_RATE goes away)
```

The plan answers question 3 before you've even looked for it: someone changed the alarm.

**2. The errors were counted**, on the real load balancer:

```bash
SUFFIX="$(terraform -chdir=infra/envs/dev output -raw alb_arn_suffix)"
aws cloudwatch get-metric-statistics --namespace AWS/ApplicationELB --metric-name HTTPCode_Target_5XX_Count \
  --dimensions Name=LoadBalancer,Value="$SUFFIX" --statistics Sum --period 60 \
  --start-time "$(date -u -d '-30 min' +%FT%TZ)" --end-time "$(date -u +%FT%TZ)" \
  --query 'sort_by(Datapoints,&Timestamp)[].[Timestamp,Sum]' --output text
```

Minutes with dozens of 5xx, and no rollback.

**3. What the alarm watched instead:**

```bash
aws cloudwatch describe-alarms --alarm-names orders-dev-deploy-5xx \
  --query 'MetricAlarms[0].[StateValue,Dimensions]' --output json
```

`INSUFFICIENT_DATA` (or `OK`), and a `LoadBalancer` value that isn't yours. `terraform plan` (step 1) shows the same difference without reading JSON.

## The fix

```bash
terraform -chdir=infra/envs/dev apply -var "image_tag=$LIVE"     # restores the alarm AND releases without flags
./scripts/approve.sh dev continue
./scripts/verify_deploy.sh dev "$LIVE"
```

Then **prove the safety net**: repeat Lab 4b. The alarm must reach `ALARM` and the deployment must roll back.

**Not fixes:**
- Only rolling back the release: users are fine today, and the next bad release goes live the same way.
- Fixing the alarm's dimension in the console: works until the next person "tidies" it; the code and AWS disagree again. Terraform is the record (2.4); the daily drift check would also have flagged this alarm the next morning.
- Lowering the threshold: the problem wasn't sensitivity, it was watching the wrong thing.

## Model explanation

The deploy alarm had been edited by hand to watch a load balancer that doesn't exist, so it never fired and the `ERROR_RATE=0.5` release finished its bake and stayed live (the real ALB's `HTTPCode_Target_5XX_Count` showed dozens of errors a minute while the alarm sat in `INSUFFICIENT_DATA`, and `terraform plan` showed the alarm's `LoadBalancer` dimension had changed); `terraform apply` restored the alarm and released the image without flags, and a repeat of Lab 4b rolled back automatically.
