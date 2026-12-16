# Burn-rate alerting (3.3): page only when the error budget is burning fast, over a long AND a short window.

locals {
  budget = 1 - var.slo_target
  windows = {
    fast_long  = { seconds = var.fast_long_seconds, burn = 14.4 }
    fast_short = { seconds = var.fast_short_seconds, burn = 14.4 }
    slow_long  = { seconds = var.slow_long_seconds, burn = 6 }
    slow_short = { seconds = var.slow_short_seconds, burn = 6 }
  }
  dims = { LoadBalancer = var.alb_arn_suffix }
}

resource "aws_cloudwatch_metric_alarm" "burn" {
  for_each            = local.windows
  alarm_name          = "orders-${var.env}-burn-${each.key}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  threshold           = each.value.burn
  treat_missing_data  = "notBreaching"

  metric_query {
    id = "req"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "RequestCount"
      dimensions  = local.dims
      period      = each.value.seconds
      stat        = "Sum"
    }
  }
  metric_query {
    id = "t5xx"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_Target_5XX_Count"
      dimensions  = local.dims
      period      = each.value.seconds
      stat        = "Sum"
    }
  }
  metric_query {
    id = "e5xx"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_ELB_5XX_Count"
      dimensions  = local.dims
      period      = each.value.seconds
      stat        = "Sum"
    }
  }
  metric_query {
    id          = "burn"
    expression  = "((FILL(t5xx,0)+FILL(e5xx,0))/FILL(req,1))/${local.budget}"
    label       = "burn rate"
    return_data = true
  }
}

resource "aws_cloudwatch_composite_alarm" "page" {
  alarm_name    = "orders-${var.env}-slo-fast-burn"
  alarm_rule    = "ALARM(\"${aws_cloudwatch_metric_alarm.burn["fast_long"].alarm_name}\") AND ALARM(\"${aws_cloudwatch_metric_alarm.burn["fast_short"].alarm_name}\")"
  alarm_actions = [var.alerts_topic_arn]
  ok_actions    = [var.alerts_topic_arn]
}

resource "aws_cloudwatch_composite_alarm" "ticket" {
  alarm_name    = "orders-${var.env}-slo-slow-burn"
  alarm_rule    = "ALARM(\"${aws_cloudwatch_metric_alarm.burn["slow_long"].alarm_name}\") AND ALARM(\"${aws_cloudwatch_metric_alarm.burn["slow_short"].alarm_name}\")"
  alarm_actions = [var.alerts_topic_arn]
}
