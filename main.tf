locals {
  cluster_name = "eks-prod-cluster"
  region       = "us-east-1"
}

module "vpc" {
  source = "./modules/vpc"

  vpc_name     = "eks-prod-vpc"
  vpc_cidr     = "10.0.0.0/16"
  cluster_name = local.cluster_name
  azs          = ["${local.region}a", "${local.region}b"]

  public_subnets      = ["10.0.1.0/24", "10.0.2.0/24"]
  private_app_subnets = ["10.0.10.0/24", "10.0.11.0/24"]
  private_db_subnets  = ["10.0.20.0/24", "10.0.21.0/24"]

  tags = {
    Environment = "prod"
    Terraform   = "true"
    Project     = "eks-platform"
  }
}



module "eks" {
  source = "./modules/eks"

  cluster_name           = local.cluster_name
  vpc_id                 = module.vpc.vpc_id
  private_app_subnet_ids = module.vpc.private_app_subnets_ids

  tags = {
    Environment = "prod"
    Terraform   = "true"
    Project     = "eks-platform"
  }
}


module "identity" {
  source = "./modules/identity"

  cluster_name      = local.cluster_name
  oidc_provider_arn = module.eks.oidc_provider_arn

  tags = {
    Environment = "prod"
    Terraform   = "true"
    Project     = "eks-platform"
  }
}

module "database" {
  source = "./modules/database"

  identifier                 = "eks-prod-postgres"
  db_name                    = "appdb"
  vpc_id                     = module.vpc.vpc_id
  database_subnet_ids        = module.vpc.database_subnet_ids
  eks_node_security_group_id = module.eks.node_security_group_id

  tags = {
    Environment = "prod"
    Terraform   = "true"
    Project     = "eks-platform"
  }
}

module "addons" {
  source = "./modules/addons"

  cluster_name           = local.cluster_name
  vpc_id                 = module.vpc.vpc_id
  region                 = local.region
  lb_controller_role_arn = module.identity.aws_load_balancer_controller_role_arn

  depends_on = [module.eks, module.identity]
}