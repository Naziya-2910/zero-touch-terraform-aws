module "vpc" {
  source = "../../modules/vpc"

  project_name         = var.project_name
  azs                  = ["ap-south-1a", "ap-south-1b"]
  public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnet_cidrs = ["10.0.11.0/24", "10.0.12.0/24"]
  db_subnet_cidrs      = ["10.0.21.0/24", "10.0.22.0/24"]
}
module "security" {
  source = "../../modules/security"

  project_name = var.project_name
  vpc_id       = module.vpc.vpc_id
}
module "alb" {
  source = "../../modules/alb"

  project_name      = var.project_name
  vpc_id            = module.vpc.vpc_id
  public_subnet_ids = module.vpc.public_subnet_ids
  alb_sg_id         = module.security.alb_sg_id
}
module "asg" {
  source = "../../modules/asg"

  project_name       = var.project_name
  private_subnet_ids = module.vpc.private_subnet_ids
  app_sg_id          = module.security.web_sg_id
  target_group_arn   = module.alb.target_group_arn
  db_host            = module.rds.db_address
  db_name            = module.rds.db_name
  db_secret_arn      = module.rds.db_secret_arn
}
module "rds" {
  source = "../../modules/rds"

  project_name  = var.project_name
  db_subnet_ids = module.vpc.db_subnet_ids
  db_sg_id      = module.security.db_sg_id
}