# Monitoring (2.8): tell a person when users are hurting, and give them one page to look at.

locals {
  name = "orders-${var.env}"
  # The two target groups (2.6). Whichever one users are on, the alarm watches both.
  target_groups = [var.target_group_arn_suffix, var.alternate_target_group_arn_suffix]
}

data "aws_region" "current" {}

# --- Who gets told: an SNS topic, and your email subscribed to it ------------------------------------
resource "aws_sns_topic" "alerts" {
  name = "${local.name}-alerts"
}

# Email subscriptions must be confirmed by clicking the link AWS emails you; until then nothing is delivered.
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# --- Alarm 1: users are getting errors ---------------------------------------------------------------
# Counts BOTH kinds of 5xx: the app's own (Target) and the load balancer's (ELB: 502/503/504 when it can't
# reach a healthy task). The deploy alarm from 2.6 counts only the app's, because its job is different:
# it rolls back a release. This one wakes a person, whatever the cause.
resource "aws_cloudwatch_metric_alarm" "errors" {
  alarm_name          = "${local.name}-5xx"
  alarm_description   = "Users are getting 5xx answers from orders-api (${var.env}). Runbook: docs/runbook.md, 'Alarm: 5xx'."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 5
  evaluation_periods  = 3
  datapoints_to_alarm = 2              # 2 bad minutes out of the last 3: one blip doesn't page anyone
  treat_missing_data  = "notBreaching" # no 5xx reported = no errors
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn] # and tell them when it's over

  metric_query {
    id = "app"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_Target_5XX_Count"
      dimensions  = { LoadBalancer = var.alb_arn_suffix }
      period      = 60
      stat        = "Sum"
    }
  }
  metric_query {
    id = "lb"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_ELB_5XX_Count"
      dimensions  = { LoadBalancer = var.alb_arn_suffix }
      period      = 60
      stat        = "Sum"
    }
  }
  metric_query {
    id          = "errors"
    expression  = "FILL(app, 0) + FILL(lb, 0)"
    label       = "5xx per minute (app + load balancer)"
    return_data = true
  }
}

# --- Alarm 2: no healthy task behind the load balancer -----------------------------------------------
# HealthyHostCount is reported per target group, and only while it has registered targets. Users can be
# on either group, so add them up: below 1 means nobody can be served.
resource "aws_cloudwatch_metric_alarm" "no_healthy_targets" {
  alarm_name          = "${local.name}-no-healthy-targets"
  alarm_description   = "No healthy orders-api task behind the load balancer (${var.env}). Runbook: docs/runbook.md, 'Alarm: no healthy targets'."
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  evaluation_periods  = 3
  datapoints_to_alarm = 2           # metrics arrive late; FILL turns a not-yet-arrived minute into 0, so never alarm on one
  treat_missing_data  = "breaching" # no data at all = no registered targets = nobody is serving
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  # A new environment needs a few minutes before its first task is healthy: don't page during bring-up.
  warm_up_configuration {
    warm_up_period_duration_in_minutes              = 10
    only_start_evaluating_after_warm_up_period_ends = true # FILL makes the window look full at once: wait the whole 10
  }

  metric_query {
    id = "tg"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HealthyHostCount"
      dimensions  = { LoadBalancer = var.alb_arn_suffix, TargetGroup = local.target_groups[0] }
      period      = 60
      stat        = "Minimum"
    }
  }
  metric_query {
    id = "alt"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HealthyHostCount"
      dimensions  = { LoadBalancer = var.alb_arn_suffix, TargetGroup = local.target_groups[1] }
      period      = 60
      stat        = "Minimum"
    }
  }
  metric_query {
    id          = "healthy"
    expression  = "FILL(tg, 0) + FILL(alt, 0)"
    label       = "healthy tasks (both target groups)"
    return_data = true
  }
}

# --- One page to look at -----------------------------------------------------------------------------
# Billed by the hour while it exists (the first 3 dashboards in an account are free). Destroyed with the env.
resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = local.name
  dashboard_body = jsonencode({
    start = "-PT3H"
    widgets = [
      {
        type = "alarm", x = 0, y = 0, width = 24, height = 3
        properties = {
          title  = "Alarms"
          alarms = [aws_cloudwatch_metric_alarm.errors.arn, aws_cloudwatch_metric_alarm.no_healthy_targets.arn]
          sortBy = "stateUpdatedTimestamp"
        }
      },
      {
        type = "metric", x = 0, y = 3, width = 12, height = 6
        properties = {
          title  = "Requests and 5xx per minute"
          region = data.aws_region.current.region
          view   = "timeSeries"
          stat   = "Sum"
          period = 60
          metrics = [
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.alb_arn_suffix, { label = "requests" }],
            [".", "HTTPCode_Target_5XX_Count", ".", ".", { label = "5xx from the app" }],
            [".", "HTTPCode_ELB_5XX_Count", ".", ".", { label = "5xx from the load balancer" }],
          ]
        }
      },
      {
        type = "metric", x = 12, y = 3, width = 12, height = 6
        properties = {
          title  = "Response time p95 (seconds; SLO: 0.3)"
          region = data.aws_region.current.region
          view   = "timeSeries"
          stat   = "p95"
          period = 60
          metrics = [
            ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.alb_arn_suffix, { label = "p95" }],
          ]
          annotations = { horizontal = [{ label = "SLO 300 ms", value = 0.3 }] }
        }
      },
      {
        type = "metric", x = 0, y = 9, width = 12, height = 6
        properties = {
          title  = "Healthy tasks per target group (blue/green: users are on one of them)"
          region = data.aws_region.current.region
          view   = "timeSeries"
          stat   = "Minimum"
          period = 60
          metrics = [
            ["AWS/ApplicationELB", "HealthyHostCount", "TargetGroup", var.target_group_arn_suffix, "LoadBalancer", var.alb_arn_suffix, { label = "${local.name}-tg" }],
            [".", ".", ".", var.alternate_target_group_arn_suffix, ".", ".", { label = "${local.name}-tg-alt" }],
          ]
        }
      },
      {
        type = "log", x = 12, y = 9, width = 12, height = 6
        properties = {
          title  = "Latest errors in the app's logs"
          region = data.aws_region.current.region
          view   = "table"
          query  = "SOURCE '${var.log_group_name}' | fields @timestamp, status, path, request_id, latency_ms\n| filter level = \"ERROR\"\n| sort @timestamp desc\n| limit 20"
        }
      },
    ]
  })
}
