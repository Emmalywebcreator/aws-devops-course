# Runbook: release, approve, roll back, answer an alarm (orders-api, dev)

Who this is for: anyone releasing orders-api to dev, or answering one of its alarms. You need the repo, your AWS admin session
(`aws login --profile p0-admin`), AWS CLI 2.34.49 or newer, and the "every new terminal" lines.
Region: `us-east-1`. Last tested: <date you followed it>.

## Release

1. Merge a pull request to `main`. The **Deploy** workflow starts.
2. If dev is down, the run publishes the image and stops there: nothing to do.
3. If dev is up, open the run. After `terraform apply`, the summary says
   **`sha-…` is on the test port, waiting for a person**.
4. Find the addresses:
   ```bash
   ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
   curl -s "http://$ALB/version"        # what users get: the old version
   curl -s "http://$ALB:8080/version"   # the new version, test traffic only
   ```

## Approve or reject

Test the new version on port 8080 (at least `/version` and a few `/orders` calls), then **within 15 minutes**:

```bash
./scripts/approve.sh dev continue     # users move to the new version, the old one stays 5 more minutes (bake)
./scripts/approve.sh dev rollback     # the new version stops; users never see it
```

No decision in 15 minutes = automatic rollback. The Deploy run turns green when `verify_deploy.sh` prints `verify: OK`.

## Automatic rollbacks (what you'll see)

- **During the bake** (5 minutes after approval), if users get 5 or more 5xx answers in a minute, the alarm
  `orders-dev-deploy-5xx` fires and ECS moves users back to the old version.
- **Before test traffic**, if the new tasks never become healthy, the circuit breaker stops the deployment.
- Either way: users stay on (or return to) the old version, the Deploy run turns **red** at
  **Check the new image is really live** (`verify: FAILED … (rolled back?)`), and the service events say why:
  ```bash
  aws ecs describe-services --cluster orders-dev --services orders-api \
    --query 'services[0].events[0:8].message' --output text | tr '\t' '\n'
  ```
- Afterwards, Terraform's state still has the rejected revision: the next normal release (or
  `terraform -chdir=infra/envs/dev apply -var image_tag=<live tag>` + approval) brings them back in line.

## Roll back a release that already finished

The bake is over and a bug shows up. Go back to the last good release (2.5):

```bash
terraform -chdir=infra/envs/dev plan  -var "image_tag=v1.0.0"   # read it: a new task definition, nothing else
terraform -chdir=infra/envs/dev apply -var "image_tag=v1.0.0"
./scripts/approve.sh dev continue                                # a rollback is a release too: same steps
./scripts/verify_deploy.sh dev v1.0.0
```

## When something's stuck

| Symptom | What to do |
|---|---|
| `approve.sh`: "isn't waiting for approval (yet?)" | The new tasks are still starting. Wait a minute, try again. |
| `approve.sh`: "no deployment in progress" | It already finished, rolled back, or timed out: read the service events (above). |
| A Deploy run waits longer than 15 minutes | The pause timed out and rolled back; `verify` will fail the run. Re-run it if the release is still wanted. |
| `Error acquiring the state lock` | Another run holds it. If no run is in progress (Actions tab), `terraform -chdir=infra/envs/dev force-unlock <ID>` (2.2). |
| Users get 5xx and nothing rolled back | Roll back (above) first. Then check the alarm: `terraform -chdir=infra/envs/dev plan` must show no changes to `aws_cloudwatch_metric_alarm.deploy_errors`. |

## Alarms (2.8)

Two alarms send email to everyone subscribed to `orders-dev-alerts`: one when they go to **ALARM**, one when they
are back to **OK**. Dashboard: CloudWatch → Dashboards → `orders-dev`.

**First, every time:** write down the time of the email, then answer three questions in order.

1. **Are users affected right now?**
   ```bash
   ALB="$(terraform -chdir=infra/envs/dev output -raw alb_dns_name)"
   for i in 1 2 3 4 5; do curl -s -m 5 -o /dev/null -w '%{http_code}\n' "http://$ALB/orders"; done
   ```
   `200` five times: users are fine right now (the alarm may be about to clear, or be wrong: see the last row below).
2. **Did we change something?** A release in the last hour (Actions → Deploy), or a deployment still in progress:
   ```bash
   aws ecs describe-services --cluster orders-dev --services orders-api \
     --query 'services[0].deployments[].[status,rolloutState,createdAt]' --output table
   ```
   If a release caused it, roll back (above). That's the fastest fix; find the bug afterwards.
3. **Did someone change AWS by hand?** Terraform compares AWS with the code:
   ```bash
   ./scripts/tf_plan.sh dev     # exit 0 = AWS matches the code; exit 2 = something differs: read what
   ```
   Anything you didn't change in code is **drift**. Applying puts AWS back the way the code says
   (`terraform -chdir=infra/envs/dev apply -var "image_tag=$(terraform -chdir=infra/envs/dev output -raw image_tag)"`).
   Then find out how the change was made and why: there may have been a good reason, and if so it belongs in the code.

### Alarm: `orders-dev-5xx` (users are getting errors)

5 or more 5xx responses a minute, in 2 of the last 3 minutes. Who answered with the error?

```bash
LB="$(terraform -chdir=infra/envs/dev output -raw alb_arn_suffix)"
for m in HTTPCode_Target_5XX_Count HTTPCode_ELB_5XX_Count; do
  printf '%s: ' "$m"; aws cloudwatch get-metric-statistics --namespace AWS/ApplicationELB --metric-name "$m" \
    --dimensions Name=LoadBalancer,Value="$LB" --statistics Sum --period 300 \
    --start-time "$(date -u -d '-15 min' +%FT%TZ)" --end-time "$(date -u +%FT%TZ)" --query 'Datapoints[].Sum' --output text; echo
done
```

- **Target** 5xx: the app answered with an error. Read its error lines (dashboard, "Latest errors"), then question 2 (did we change something?).
- **ELB** 5xx: the load balancer couldn't get an answer from a healthy task (502, 503, 504). Go to the next alarm's steps.

### Alarm: `orders-dev-no-healthy-targets` (nobody can serve users)

```bash
for tg in orders-dev-tg orders-dev-tg-alt; do
  arn="$(aws elbv2 describe-target-groups --names "$tg" --query 'TargetGroups[0].TargetGroupArn' --output text)"
  echo "$tg:"; aws elbv2 describe-target-health --target-group-arn "$arn" \
    --query 'TargetHealthDescriptions[].[Target.Id,TargetHealth.State,TargetHealth.Reason]' --output text
done
aws ecs describe-services --cluster orders-dev --services orders-api \
  --query 'services[0].events[0:8].message' --output text | tr '\t' '\n'
```

| What you see | Likely cause | Next |
|---|---|---|
| `unhealthy  Target.Timeout` | The load balancer can't reach the task at all (network, security groups) | Question 3: `tf_plan.sh` |
| `unhealthy  Target.ResponseCodeMismatch` | The app answers `/health`, but not with `200` | App logs; question 2 |
| No targets, and events say tasks keep stopping | Tasks crash at start | `aws ecs describe-tasks` (`stoppedReason`); question 2 |
| Targets `healthy`, curl gets `200`, alarm still in ALARM | The alarm is watching the wrong thing | Compare the alarm's metrics with the live target group |

## After an incident: write it up

Within a day, copy `docs/incidents/TEMPLATE.md` to `docs/incidents/<date>-<short-name>.md`, fill it in, and open a
pull request. Times come from your notes and from the alarm history:

```bash
aws cloudwatch describe-alarm-history --alarm-name orders-dev-no-healthy-targets --history-item-type StateUpdate \
  --query 'AlarmHistoryItems[].[Timestamp,HistorySummary]' --output text
```
