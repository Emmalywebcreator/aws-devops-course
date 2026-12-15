# The dev environment: a network, the orders-api service and its monitoring, from the three modules.

data "aws_ecr_repository" "app" {
  name = "aws-devops-platform" # created by infra/bootstrap
}

module "network" {
  source = "../../modules/network"
  env    = var.env
}

module "ecs_service" {
  source            = "../../modules/ecs-service"
  env               = var.env
  image_uri         = "${data.aws_ecr_repository.app.repository_url}:${var.image_tag}"
  desired_count     = var.desired_count
  vpc_id            = module.network.vpc_id
  public_subnet_ids = module.network.public_subnet_ids

  # failure_flags (2.6) is empty unless you set it for a drill, e.g. -var 'failure_flags={ERROR_RATE="0.5"}'.
  container_env = merge({ LOG_LEVEL = "INFO" }, var.failure_flags)

  require_approval = var.require_approval
}

# Alarms, an email when they fire, and a dashboard (2.8).
module "monitoring" {
  source                            = "../../modules/monitoring"
  env                               = var.env
  alb_arn_suffix                    = module.ecs_service.alb_arn_suffix
  target_group_arn_suffix           = module.ecs_service.target_group_arn_suffix
  alternate_target_group_arn_suffix = module.ecs_service.alternate_target_group_arn_suffix
  log_group_name                    = module.ecs_service.log_group_name
  alert_email                       = var.alert_email
}
