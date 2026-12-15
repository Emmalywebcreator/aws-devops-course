# Self-check answers · 2.8 Observability II: alarms, dashboards, incident drill

> Not linked from the module.

**1. Why an SNS topic.** The alarm only knows "publish to this topic"; SNS delivers to every subscriber. Who gets told is separate from what's watched: to alert a second person, subscribe their address to `orders-dev-alerts` (and they confirm it). No alarm changes, and every alarm that publishes to the topic reaches them.

**2. Which 5xx each alarm counts.** `orders-dev-5xx` exists to tell a person that users are getting errors, *whatever the cause*. When no task can answer (the drill), the errors come from the load balancer (`ELB` 503/504), not the app, so it must count both. The deploy alarm exists to roll back a **release**. A bad release shows up as the app's own 5xx (`Target`). Load-balancer 5xx can have causes a rollback wouldn't fix (the drill's security group), and rolling back on them would only add a second change in the middle of an incident.

**3. Both target groups.** With blue/green, users are on one target group, and each release moves them to the other. `HealthyHostCount` is per target group and only reported while a group has registered targets. Adding both up gives "healthy tasks serving users", before and after every release. If it watched only `orders-dev-tg`: after the next release moves users to `orders-dev-tg-alt`, `orders-dev-tg` has no data → missing data is breaching → `ALARM` while users are fine (the debugging lab). Worse, if someone then set missing data to `notBreaching`, the alarm would stay `OK` during a real outage.

**4. Missing data.** For 5xx, the load balancer reports the metric only when there's a nonzero value: an empty minute means no errors, so `notBreaching`. For healthy tasks, the metric is reported whenever targets are registered: an empty minute means **no registered targets at all**, which means nobody can serve users. That's the worst case, so `breaching`.

**5. 2 of 3.** It stops a single bad minute (a blip: one slow task restart, a few errors) from emailing anyone; two bad minutes out of three do. It costs detection time: about 2–3 minutes longer before the email, plus the minute or so metrics take to arrive.

**6. Testing the email.**

```bash
aws cloudwatch set-alarm-state --alarm-name orders-dev-5xx --state-value ALARM --state-reason "test"
```

An `ALARM` email arrives, then an `OK` email when the next evaluation puts the alarm back. (`aws sns publish` to the topic tests only the SNS-to-email half.)

**7. The drill's evidence, and why Terraform.** Three outputs: load-balancer 5xx with zero app 5xx (it's not the app); target health `unhealthy` with `Target.Timeout`, plus ECS events about failed health checks (the load balancer can't reach the tasks); and `tf_plan.sh` planning to create `app_from_alb` (the rule is missing from AWS but not from the code: drift).

`terraform apply` restores exactly what the code says, after a plan you can read first, and leaves no difference for the next person to find. A console fix is a second hand-made change: it may not match the code, and nothing proves that it does.

**8. Blameless.** "Dev's only rule allowing the load balancer to reach the tasks could be deleted by hand in the console, and nothing stopped or flagged the change until the alarms fired; drift was checked only once a day." Actions, any one: changes to dev only through pull requests, with read-only console access day to day; run the drift check more often; describe each rule in code so people know what it's for.
