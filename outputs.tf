output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "db_instance_endpoint" {
  value = module.database.db_instance_endpoint
}

output "lb_controller_role_arn" {
  value = module.identity.aws_load_balancer_controller_role_arn
}

output "db_master_user_secret_arn" {
  value = module.database.db_master_user_secret_arn
}