locals {
  azs = ["${var.region}a", "${var.region}b"]

  common_tags = {
    Environment = var.environment
    Project     = var.project_name
    Terraform   = "true"
  }
}

module "vpc" {
  source = "./modules/vpc"

  vpc_name     = var.vpc_name
  vpc_cidr     = var.vpc_cidr
  cluster_name = var.cluster_name
  azs          = local.azs

  public_subnets      = var.public_subnets
  private_app_subnets = var.private_app_subnets
  private_db_subnets  = var.private_db_subnets
}


module "eks" {
  source = "./modules/eks"

  cluster_name                 = var.cluster_name
  vpc_id                       = module.vpc.vpc_id
  private_app_subnet_ids       = module.vpc.private_app_subnets_ids
  endpoint_public_access_cidrs = var.eks_public_access_cidrs
}


module "identity" {
  source = "./modules/identity"

  cluster_name      = var.cluster_name
  oidc_provider_arn = module.eks.oidc_provider_arn
}


module "database" {
  source = "./modules/database"

  identifier                 = var.db_identifier
  db_name                    = var.db_name
  vpc_id                     = module.vpc.vpc_id
  database_subnet_ids        = module.vpc.private_db_subnets_ids
  eks_node_security_group_id = module.eks.node_security_group_id
}

module "addons" {
  source = "./modules/addons"

  cluster_name           = var.cluster_name
  vpc_id                 = module.vpc.vpc_id
  region                 = var.region
  lb_controller_role_arn = module.identity.aws_load_balancer_controller_role_arn
  tags                   = local.common_tags

  depends_on = [module.eks, module.identity]
}