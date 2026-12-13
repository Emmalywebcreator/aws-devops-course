# Solution · 2.3 debugging lab: "the deploy job can't register the task definition"

> Not linked from the module. Try it first.

## The cause

The teammate removed the `PassDevTaskRolesToEcs` statement from `gha-deploy`'s `deploy-dev` policy: the one that allows `iam:PassRole` on the two `orders-dev` roles, to ECS. Every deploy registers a new task definition, and a task definition names an execution role and a task role. Naming them *hands* them to ECS, which needs `iam:PassRole`. Without it, `RegisterTaskDefinition` is refused, `terraform apply` fails, and the service keeps running the old revision.

## Diagnosis path

**1. Read the error** in the failed step (**Roll out the new image (terraform apply)**). It has the shape:

```text
Error: creating ECS Task Definition (orders-dev): … AccessDeniedException: User: arn:aws:sts::<account-id>:assumed-role/gha-deploy/…
is not authorized to perform: iam:PassRole on resource: arn:aws:iam::<account-id>:role/orders-dev-task-exec …
```

- **Who:** the `gha-deploy` role (assumed by the workflow).
- **What:** `iam:PassRole`.
- **On what:** the `orders-dev-task-exec` role.
- **During:** creating the task definition.

(The exact wording varies; the action, the role and the resource are what matter.)

**2. Why that permission:** registering a task definition gives ECS the right to act as the roles it names, so AWS checks that the caller may pass those roles (concepts: `iam:PassRole`). That's what stops a deploy pipeline from starting a task with an admin role.

**3. Compare deployed with code:** this is drift (1.4, 1.5): a Terraform-managed policy changed by hand.

```bash
terraform -chdir=infra/bootstrap plan
#   ~ resource "aws_iam_role_policy" "gha_deploy_dev" {
#       ~ policy = jsonencode( … + "iam:PassRole" … + "iam:PassedToService" … )
#   Plan: 0 to add, 1 to change, 0 to destroy.
```

(On some accounts the plan can list more than one change; read each.)

## The fix

```bash
terraform -chdir=infra/bootstrap apply        # puts the statement back exactly as the code says
```

Then **Re-run failed jobs** on the Deploy run: `deploy` registers the task definition, rolls out, and `verify_deploy.sh` prints `OK`.

**Not fixes:**
- Adding `iam:PassRole` on `"*"` (or attaching `IAMFullAccess`): it works, and it lets the pipeline hand *any* role, including admin ones, to a task it starts: exactly the escalation PassRole exists to stop.
- Re-adding the statement by hand in the console: it works today, and it's drift again, with no review; the next person to read `deploy-permissions.tf` sees something different from what's deployed.

## Model explanation

Someone had removed the `iam:PassRole` statement from `gha-deploy`'s `deploy-dev` policy, so registering the new task definition (which hands the `orders-dev` roles to ECS) was denied (the deploy log said `is not authorized to perform: iam:PassRole on resource: …orders-dev-task-exec`, and `terraform plan` on `bootstrap` showed the missing statement); `terraform apply` restored it and the re-run deployed.
