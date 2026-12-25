terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Values come from backend.hcl (see backend.hcl.example), so no account details live in git.
  backend "s3" {}
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project     = var.project
      Environment = var.environment
      ManagedBy   = "terraform"
      Repository  = "github.com/ayaz013/ecs-fargate-payments-api"
    }
  }
}

locals {
  name = "${var.project}-${var.environment}"
}

module "network" {
  source             = "../../modules/network"
  name               = local.name
  cidr_block         = var.vpc_cidr
  availability_zones = var.availability_zones
  enable_nat_gateway = var.enable_nat_gateway
}

module "ecr" {
  source = "../../modules/ecr"
  name   = var.project
}

module "service" {
  source            = "../../modules/ecs_service"
  name              = local.name
  environment       = var.environment
  vpc_id            = module.network.vpc_id
  public_subnet_ids = module.network.public_subnet_ids
  task_subnet_ids   = var.enable_nat_gateway ? module.network.private_subnet_ids : module.network.public_subnet_ids
  assign_public_ip  = !var.enable_nat_gateway
  image             = "${module.ecr.repository_url}:${var.image_tag}"
  app_version       = var.image_tag
  min_tasks         = var.min_tasks
  max_tasks         = var.max_tasks
  use_fargate_spot  = var.use_fargate_spot
  certificate_arn   = var.certificate_arn
}

module "observability" {
  source                  = "../../modules/observability"
  name                    = local.name
  project_tag             = var.project
  cluster_name            = module.service.cluster_name
  service_name            = module.service.service_name
  alb_arn_suffix          = module.service.alb_arn_suffix
  target_group_arn_suffix = module.service.target_group_arn_suffix
  log_group_name          = module.service.log_group_name
  alert_email             = var.alert_email
  budget_email            = var.alert_email
  monthly_budget_usd      = var.monthly_budget_usd
}
