output "vpc_id" {
  value = module.network.vpc_id
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "alb_dns_name" {
  value = module.ecs_service.alb_dns_name
}

output "alb_arn_suffix" {
  value = module.ecs_service.alb_arn_suffix
}

output "target_group_arn_suffix" {
  value = module.ecs_service.target_group_arn_suffix
}

output "cluster_name" {
  value = module.ecs_service.cluster_name
}

output "service_name" {
  value = module.ecs_service.service_name
}

output "task_exec_role_name" {
  value = module.ecs_service.task_exec_role_name
}

output "task_role_name" {
  value = module.ecs_service.task_role_name
}

output "log_group_name" {
  value = module.ecs_service.log_group_name
}

output "image_tag" {
  description = "The image tag currently deployed."
  value       = var.image_tag
}

output "alternate_target_group_arn_suffix" {
  value = module.ecs_service.alternate_target_group_arn_suffix
}

output "test_url" {
  value = module.ecs_service.test_url
}

output "alerts_topic_arn" {
  value = module.monitoring.alerts_topic_arn
}

output "dashboard_name" {
  value = module.monitoring.dashboard_name
}

output "alarm_names" {
  value = module.monitoring.alarm_names
}
