output "db_instance_endpoint" {
  description = "Connection endpoint for the RDS instance"
  value       = module.db.db_instance_endpoint
}

output "db_master_user_secret_arn" {
  description = "Secrets Manager ARN storing the RDS master password"
  value       = module.db.db_instance_master_user_secret_arn
}

