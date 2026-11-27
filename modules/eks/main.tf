module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"

  cluster_name    = var.cluster_name
  cluster_version = "1.30"

  cluster_endpoint_public_access  = true
  cluster_endpoint_private_access = true

  vpc_id     = var.vpc_id
  subnet_ids = var.private_app_subnet_ids

  eks_managed_node_groups = {
    general_purpose = {
      min_size     = 2
      max_size     = 5
      desired_size = 2

      instance_type = ["t3.medium"]
      capacity_type = "ON_DEMAND"

      labels = {
        role = "general"
      }
    }
  }

  enable_irsa = true

  tags = var.tags
}