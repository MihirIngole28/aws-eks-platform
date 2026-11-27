output "vpc_id" {
  value = module.vpc.vpc_id
}

output "public_subnets_ids" {
  value = module.vpc.public_subnets
}

output "private_app_subnets_ids" {
  value = module.vpc.private_subnets
}

output "private_db_subnets_ids" {
  value = module.vpc.database_subnets
}