# The dev environment: a network and the orders-api service, from the two modules.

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

  container_env = {
    LOG_LEVEL = "INFO"
  }
}
