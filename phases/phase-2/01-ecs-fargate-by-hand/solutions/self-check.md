# Self-check answers · 2.1 ECS on Fargate by hand

> Not linked from the module.

**1. Task definition, task, service.** A **task definition** is the recipe (image, CPU/memory, ports, environment, logging, roles), versioned as revisions. A **task** is one running copy of it. A **service** keeps a desired number of tasks running, replaces any that stop, and registers them with a load balancer. A nightly cleanup job runs and finishes: a **task** (started on a schedule). `orders-api` must stay up and be reachable: a **service**.

**2. Lab 2 vs Lab 4.** In Lab 2 the task was started with `run-task`: nothing owned it, so when it stopped, nothing compared "should be running" with "is running". In Lab 4 the task belonged to the `orders-api` service with desired count 1: the service saw running = 0 < desired = 1 and started a replacement (and registered it in the target group).

**3. Roles.** The **task execution role** is used by ECS on the task's behalf *before and around* your code: pulling the image from your private ECR repository and sending the container's logs to CloudWatch (`AmazonECSTaskExecutionRolePolicy`). A **task role** would give *your code* AWS permissions; `orders-api` makes no AWS calls, so it needs none.

**4. `ip` targets, two subnets.** With `awsvpc` networking (the only mode on Fargate), each task has its own network interface and IP; there's no instance to register, so the target group must target IP addresses. An ALB must be placed in at least two subnets in different availability zones, so it keeps working if one zone fails.

**5. `app-sg`.** "Allow TCP 8000 from anything in the security group `orders-byhand-alb-sg`" (that is, only from the load balancer). The tasks have public IPs so they can reach ECR without a NAT gateway; if port 8000 were open to `0.0.0.0/0`, anyone could call the tasks directly, skipping the load balancer (and anything you later put on it). With the group rule, the public IP is only useful for outbound traffic.

**6. Scaled to 0.** The load balancer still bills (USD 0.0225/hour ≈ 0.54/day) and its two public IPv4 addresses (≈ 0.24/day): about **USD 0.78/day** for nothing. Better: tear the whole thing down (this module's section 9) and rebuild next time; or, once it's in code (Terraform), destroy and re-apply.

**7. `Target.Timeout`.** The health check got no reply. Causes: the security group in front of the tasks doesn't allow the load balancer (the debugging lab), or the app isn't listening on the target port / on `0.0.0.0` (1.2's drill fault 1), or a network ACL blocks it. `aws ec2 describe-security-groups --group-ids "$APP_SG"` shows the first; the task's logs (`aws logs tail /ecs/orders-byhand`) and the task definition's port mapping show the second.

**8. No NAT.** The tasks are in **public** subnets with public IPs, so they reach ECR (and the internet) through the internet gateway directly; inbound is still locked down by `app-sg`. In **private** subnets they'd have no public IP and no route to the internet gateway, so pulling the image would need a NAT gateway (≈ USD 1.10/day, 0.5) or VPC endpoints for ECR, S3 and CloudWatch Logs.
