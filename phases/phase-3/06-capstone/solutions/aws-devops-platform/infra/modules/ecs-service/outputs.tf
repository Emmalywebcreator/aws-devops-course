output "alb_dns_name" {
  description = "Public DNS name of the load balancer."
  value       = aws_lb.this.dns_name
}

output "alb_arn_suffix" {
  description = "Load balancer ARN suffix (used by CloudWatch metrics)."
  value       = aws_lb.this.arn_suffix
}

output "target_group_arn_suffix" {
  description = "Target group ARN suffix (used by CloudWatch metrics)."
  value       = aws_lb_target_group.app.arn_suffix
}

output "cluster_name" {
  description = "ECS cluster name."
  value       = aws_ecs_cluster.this.name
}

output "service_name" {
  description = "ECS service name."
  value       = aws_ecs_service.app.name
}

output "task_exec_role_name" {
  description = "Name of the task execution role."
  value       = aws_iam_role.task_exec.name
}

output "task_role_name" {
  description = "Name of the task role (the app's own permissions)."
  value       = aws_iam_role.task.name
}

output "log_group_name" {
  description = "CloudWatch log group for the app."
  value       = aws_cloudwatch_log_group.app.name
}

output "alternate_target_group_arn_suffix" {
  description = "The second target group's ARN suffix: blue/green alternates traffic between the two (2.6)."
  value       = aws_lb_target_group.alt.arn_suffix
}

output "test_url" {
  description = "Where the NEW version answers during a blue/green deployment (2.6)."
  value       = "http://${aws_lb.this.dns_name}:${var.test_listener_port}"
}

output "alb_zone_id" {
  description = "The load balancer's own hosted zone ID, for a Route 53 alias record (3.6)."
  value       = aws_lb.this.zone_id
}
