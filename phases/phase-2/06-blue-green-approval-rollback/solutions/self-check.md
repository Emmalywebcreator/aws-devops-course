# Self-check answers · 2.6 Safe releases II: blue/green, approval, automatic rollback

> Not linked from the module.

**1. One release.** `terraform apply` registers a new task definition and updates the service. ECS starts the new ("green") task in the target group that isn't live. When it's healthy, ECS moves the **test** rule (port 8080) to green: testers reach green, users (port 80) still reach blue. The **pause hook** holds the deployment. A person tests on 8080 and runs `approve.sh dev continue`. ECS moves the **production** rule to green: users now reach green; blue keeps running for the **5-minute bake**. If the alarm stays quiet, ECS stops blue; the deployment is complete and the old task is gone.

**2. Rules, not default actions; `ignore_changes`.** ECS moves traffic by changing a **listener rule's** forward weights (100/0 → 0/100), and the service is configured with the rules' ARNs (`production_listener_rule`, `test_listener_rule`). So each listener's default action just answers 404, and one rule per listener does the forwarding. ECS changes those weights during every deployment; without `ignore_changes = [action]`, every `plan` would show the rules as drifted and the next `apply` would push traffic back to whichever target group the code names, possibly the one with no tasks.

**3. PassRole on the infrastructure role.** The service names `orders-dev-ecs-infra` as the role ECS uses to change the load balancer. Updating the service (which every deploy does) hands that role to ECS, and handing a role to a service needs `iam:PassRole` (2.3). Only to `ecs.amazonaws.com`, because that's the one service that should ever act as it; passing it anywhere else would be someone borrowing its load-balancer permissions.

**4. CI can't approve.** Approving is `ecs:ContinueServiceDeployment`, and `gha-deploy` doesn't have it: the pipeline that proposes a release can't also accept it. A person approves with their own credentials. If nobody does within 15 minutes, the pause hook's timeout action, `ROLLBACK`, applies: green stops and users never see it (and `verify_deploy.sh` turns the Deploy run red).

**5. Lab 4b's rollback.** The deployment alarm: during the bake, users' requests reached green, half of `/orders` answered 500, the load balancer's `HTTPCode_Target_5XX_Count` passed 5 in a minute, the alarm went to `ALARM`, and ECS (configured with `alarms { rollback = true }`) failed the deployment and moved the production rule back to blue. The circuit breaker didn't act because the green task was **healthy**: `/health` answered 200; only `/orders` failed. The circuit breaker only counts tasks that fail to start or fail health checks.

**6. `notBreaching`.** Dev often has no traffic for minutes or hours: no requests means no 5xx data points. `notBreaching` treats a minute with no data as fine. With `breaching`, every quiet minute would put the alarm in `ALARM`, and any deployment during a quiet period would be rolled back for no reason.

**7. Extra cost.** From green's start to blue's stop (start + test + approval + 5-minute bake, ≈ 15–20 minutes), two tasks run instead of one: one more task (≈ USD 0.0123/h) and its public IPv4 (≈ USD 0.005/h), ≈ USD 0.017/h, so about half a cent per release. The second target group, test listener and rules cost nothing extra.

**8. A finished release.** The bake-time rollback just moves the production rule back to blue, which is still running. Once the bake is over, blue is gone, so there's nothing to switch back to. Rolling back is then a new release of an older image: `terraform -chdir=infra/envs/dev apply -var image_tag=v1.0.0`, then `./scripts/approve.sh dev continue`, then `verify_deploy.sh dev v1.0.0`.
