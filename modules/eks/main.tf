module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  name               = var.cluster_name
  kubernetes_version = "1.37"

  endpoint_public_access       = true
  endpoint_public_access_cidrs = var.endpoint_public_access_cidrs
  endpoint_private_access      = true

  enable_cluster_creator_admin_permissions = true

  enable_irsa = true

  vpc_id     = var.vpc_id
  subnet_ids = var.private_app_subnet_ids

  addons = {
    vpc-cni = {
      before_compute = true
    }

    coredns    = {}
    kube-proxy = {}
  }

  eks_managed_node_groups = {
    general_purpose = {

      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = ["t3.medium"]
      capacity_type  = "ON_DEMAND"

      min_size     = 2
      max_size     = 5
      desired_size = 2

      labels = {
        role = "general"
      }
    }
  }

  tags = var.tags
}