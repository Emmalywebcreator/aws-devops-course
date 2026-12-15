output "alerts_topic_arn" {
  description = "SNS topic every alarm sends to. Later alarms (other modules) send here too."
  value       = aws_sns_topic.alerts.arn
}

output "alarm_names" {
  value = [aws_cloudwatch_metric_alarm.errors.alarm_name, aws_cloudwatch_metric_alarm.no_healthy_targets.alarm_name]
}

output "dashboard_name" {
  value = aws_cloudwatch_dashboard.this.dashboard_name
}
