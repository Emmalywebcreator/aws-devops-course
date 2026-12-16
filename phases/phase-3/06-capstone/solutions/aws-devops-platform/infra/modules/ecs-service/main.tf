locals {
  name      = "orders-${var.env}"
  container = "orders-api"
  port      = 8000
  https     = var.certificate_arn != "" # 3.6 HTTPS track
}

data "aws_region" "current" {}

# --- Security groups: the world may call the ALB; only the ALB may call the tasks ------------------
resource "aws_security_group" "alb" {
  name        = "${local.name}-alb-sg"
  description = "${local.name} ALB: HTTP from anywhere, test port for blue/green"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

# 3.6 HTTPS track: users on 443 (port 80 only redirects).
resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  count             = local.https ? 1 : 0
  security_group_id = aws_security_group.alb.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

# Test traffic (2.6): during a blue/green deployment, port 8080 reaches the NEW version before users do.
resource "aws_vpc_security_group_ingress_rule" "alb_test" {
  security_group_id = aws_security_group.alb.id
  ip_protocol       = "tcp"
  from_port         = var.test_listener_port
  to_port           = var.test_listener_port
  cidr_ipv4         = "0.0.0.0/0" # dev only: a real team limits this to its own network
}

resource "aws_vpc_security_group_egress_rule" "alb_to_tasks" {
  security_group_id            = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = local.port
  to_port                      = local.port
  referenced_security_group_id = aws_security_group.app.id
}

resource "aws_security_group" "app" {
  name        = "${local.name}-app-sg"
  description = "${local.name} tasks: ${local.port} from the ALB only"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = local.port
  to_port                      = local.port
  referenced_security_group_id = aws_security_group.alb.id
}

resource "aws_vpc_security_group_egress_rule" "app_out" {
  security_group_id = aws_security_group.app.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0" # pull the image from ECR, send logs (no NAT: via the internet gateway)
}

# --- Logs --------------------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/${local.name}"
  retention_in_days = 14
}

# --- Roles: execution role (ECS pulls the image, writes logs, reads secrets) and task role (the app) ---
data "aws_iam_policy_document" "ecs_tasks_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "task_exec" {
  name               = "${local.name}-task-exec"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_trust.json
}

resource "aws_iam_role_policy_attachment" "task_exec" {
  role       = aws_iam_role.task_exec.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# Read exactly the secrets the container is given, and nothing else (none if container_secrets is empty).
data "aws_iam_policy_document" "read_secrets" {
  count = length(var.container_secrets) > 0 ? 1 : 0
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = values(var.container_secrets)
  }
}

resource "aws_iam_role_policy" "read_secrets" {
  count  = length(var.container_secrets) > 0 ? 1 : 0
  name   = "read-container-secrets"
  role   = aws_iam_role.task_exec.id
  policy = data.aws_iam_policy_document.read_secrets[0].json
}

resource "aws_iam_role" "task" {
  name               = "${local.name}-task"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_trust.json
  # No permissions yet: orders-api calls no AWS API.
}

# --- Cluster, task definition, service ---------------------------------------------------------------
resource "aws_ecs_cluster" "this" {
  name = local.name
}

resource "aws_ecs_task_definition" "app" {
  family                   = local.name
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = aws_iam_role.task_exec.arn
  task_role_arn            = aws_iam_role.task.arn

  # The app, plus (3.3, only when enable_tracing) the ADOT collector that forwards its traces to X-Ray.
  container_definitions = jsonencode(concat([{
    name         = local.container
    image        = var.image_uri
    essential    = true
    portMappings = [{ containerPort = local.port, protocol = "tcp" }]
    environment  = [for k, v in local.app_env : { name = k, value = v }]
    secrets      = [for k, v in var.container_secrets : { name = k, valueFrom = v }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.app.name
        awslogs-region        = data.aws_region.current.region
        awslogs-stream-prefix = "app"
      }
    }
    }], var.enable_tracing ? [{
    name      = "adot-collector"
    image     = "public.ecr.aws/aws-observability/aws-otel-collector:v0.51.0"
    essential = false # if the collector stops, the app keeps serving (it just stops sending traces)
    command   = ["--config=/etc/ecs/ecs-default-config.yaml"]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.app.name
        awslogs-region        = data.aws_region.current.region
        awslogs-stream-prefix = "adot"
      }
    }
  }] : []))
}

# 3.3: the app's settings, plus what tracing needs when it's on (ENV names the environment in X-Ray).
locals {
  app_env = merge(var.container_env, var.enable_tracing ? { OTEL_ENABLED = "1", ENV = var.env } : {})
}

# 3.3: the collector sends traces with the TASK role's credentials (the task's own permissions, not ECS's).
resource "aws_iam_role_policy_attachment" "xray" {
  count      = var.enable_tracing ? 1 : 0
  role       = aws_iam_role.task.name
  policy_arn = "arn:aws:iam::aws:policy/AWSXRayDaemonWriteAccess"
}

resource "aws_lb" "this" {
  name               = "${local.name}-alb"
  load_balancer_type = "application"
  internal           = false
  subnets            = var.public_subnet_ids
  security_groups    = [aws_security_group.alb.id]
}

# Two target groups (2.6): blue/green needs somewhere to put the new version next to the old one.
# Which one is "blue" changes with every deployment; ECS keeps track.
resource "aws_lb_target_group" "app" {
  name        = "${local.name}-tg"
  port        = local.port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    path    = "/health"
    matcher = "200"
  }
}

resource "aws_lb_target_group" "alt" {
  name        = "${local.name}-tg-alt"
  port        = local.port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    path    = "/health"
    matcher = "200"
  }
}

# Listeners answer 404 by default; a RULE forwards the traffic, because ECS shifts traffic by
# changing a rule's weights (100/0 -> 0/100), not a listener's default action.
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"

  # With HTTPS (3.6): send every HTTP request to the same address on https://, permanently.
  dynamic "default_action" {
    for_each = local.https ? [1] : []
    content {
      type = "redirect"
      redirect {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
  }

  # Without HTTPS: 404 unless a rule matches (the production rule below).
  dynamic "default_action" {
    for_each = local.https ? [] : [1]
    content {
      type = "fixed-response"
      fixed_response {
        content_type = "text/plain"
        message_body = "no route"
        status_code  = "404"
      }
    }
  }
}

# 3.6 HTTPS track: the listener users reach, holding the certificate. The production rule moves here.
resource "aws_lb_listener" "https" {
  count             = local.https ? 1 : 0
  load_balancer_arn = aws_lb.this.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06" # TLS 1.3 and 1.2 only
  certificate_arn   = var.certificate_arn

  default_action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "no route"
      status_code  = "404"
    }
  }
}

resource "aws_lb_listener" "test" {
  load_balancer_arn = aws_lb.this.arn
  port              = var.test_listener_port
  protocol          = "HTTP"

  default_action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "no route"
      status_code  = "404"
    }
  }
}

resource "aws_lb_listener_rule" "production" {
  # HTTPS on (3.6): users' traffic is on 443. Switching changes the rule's listener, which replaces the rule:
  # do it while the env is down, never on a running service.
  listener_arn = local.https ? aws_lb_listener.https[0].arn : aws_lb_listener.http.arn
  priority     = 1

  condition {
    path_pattern {
      values = ["/*"]
    }
  }

  action {
    type = "forward"
    forward {
      target_group {
        arn    = aws_lb_target_group.app.arn
        weight = 100
      }
      target_group {
        arn    = aws_lb_target_group.alt.arn
        weight = 0
      }
    }
  }

  # ECS moves the weights during every deployment. Without this, every plan would "fix" them back.
  lifecycle {
    ignore_changes = [action]
  }
}

resource "aws_lb_listener_rule" "test" {
  listener_arn = aws_lb_listener.test.arn
  priority     = 1

  condition {
    path_pattern {
      values = ["/*"]
    }
  }

  action {
    type = "forward"
    forward {
      target_group {
        arn    = aws_lb_target_group.app.arn
        weight = 100
      }
      target_group {
        arn    = aws_lb_target_group.alt.arn
        weight = 0
      }
    }
  }

  lifecycle {
    ignore_changes = [action]
  }
}

# The role ECS itself uses to change the listener rules and target groups during a deployment.
data "aws_iam_policy_document" "ecs_infra_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ecs_infra" {
  name               = "${local.name}-ecs-infra"
  assume_role_policy = data.aws_iam_policy_document.ecs_infra_trust.json
}

resource "aws_iam_role_policy_attachment" "ecs_infra" {
  role       = aws_iam_role.ecs_infra.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonECSInfrastructureRolePolicyForLoadBalancers"
}

# Automatic rollback on errors (2.6): if users get 5xx answers during a deployment, ECS rolls back.
resource "aws_cloudwatch_metric_alarm" "deploy_errors" {
  alarm_name          = "${local.name}-deploy-5xx"
  alarm_description   = "Rolls back an orders-api deployment when the app answers 5xx (used by the ECS service, not for paging)"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_Target_5XX_Count"
  dimensions          = { LoadBalancer = aws_lb.this.arn_suffix }
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 5
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching" # no traffic is not an error
}

resource "aws_ecs_service" "app" {
  name             = "orders-api"
  cluster          = aws_ecs_cluster.this.id
  task_definition  = aws_ecs_task_definition.app.arn
  desired_count    = var.desired_count
  launch_type      = "FARGATE"
  platform_version = "1.4.0"

  # ECS's own deployment controller (2.2), now with the blue/green strategy (2.6).
  deployment_controller {
    type = "ECS"
  }

  deployment_configuration {
    strategy             = "BLUE_GREEN"
    bake_time_in_minutes = var.bake_time_minutes # keep blue running this long after users reach green

    # The approval step: pause once green has test traffic, until a person says continue (or rollback).
    dynamic "lifecycle_hook" {
      for_each = var.require_approval ? [1] : []
      content {
        target_type      = "PAUSE"
        lifecycle_stages = ["POST_TEST_TRAFFIC_SHIFT"]
        timeout_configuration {
          action             = "ROLLBACK" # nobody approved in time: keep the old version
          timeout_in_minutes = var.approval_timeout_minutes
        }
      }
    }
  }

  # Roll back if the deploy alarm fires during the deployment (including the bake time).
  alarms {
    alarm_names = [aws_cloudwatch_metric_alarm.deploy_errors.alarm_name]
    enable      = true
    rollback    = true
  }

  # If a new deployment's tasks never become healthy, stop it and go back to the last deployment that worked.
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = var.public_subnet_ids
    security_groups  = [aws_security_group.app.id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.app.arn
    container_name   = local.container
    container_port   = local.port

    advanced_configuration {
      alternate_target_group_arn = aws_lb_target_group.alt.arn
      production_listener_rule   = aws_lb_listener_rule.production.arn
      test_listener_rule         = aws_lb_listener_rule.test.arn
      role_arn                   = aws_iam_role.ecs_infra.arn
    }
  }

  health_check_grace_period_seconds = 60

  # On destroy, delete the service even if tasks are still running (a dev environment, nothing to drain).
  force_delete = true

  # The listener rules must exist before the service registers targets; the execution role must be able
  # to pull the image before tasks start; ECS needs its infrastructure role to move traffic (and all of
  # them must outlive the service on destroy).
  depends_on = [
    aws_lb_listener_rule.production,
    aws_lb_listener_rule.test,
    aws_iam_role_policy_attachment.task_exec,
    aws_iam_role_policy_attachment.ecs_infra,
  ]
}
