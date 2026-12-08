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

  cluster_name = local.cluster_name
  oidc_provider_arn = module.eks.oidc_provider_arn

  tags = {
    Environment = "prod"
    Terraform = "true"
    Project = "eks-platform"
  }
}