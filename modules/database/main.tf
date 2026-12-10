
resource "aws_security_group" "rds" {
  name        = "${var.identifier}-sg"
  description = "Allow inbound database security traffic strictly from EKS worker nodes"
  vpc_id      = var.vpc_id
  tags        = var.tags
}


resource "aws_vpc_security_group_ingress_rule" "postgres_from_eks" {
  security_group_id            = aws_security_group.rds.id
  description                  = "PostgreSQL from EKS worker nodes"
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
  referenced_security_group_id = var.eks_node_security_group_id
}


module "db" {
  source  = "terraform-aws-modules/rds/aws"
  version = "~> 7.0"

  identifier = var.identifier

  engine               = "postgres"
  engine_version       = "18.7"
  family               = "postgres18"
  major_engine_version = "18"
  instance_class       = var.instance_class

  allocated_storage     = 20
  max_allocated_storage = 50
  storage_encrypted     = true

  backup_retention_period = var.backup_retention_period
  deletion_protection     = var.deletion_protection
  skip_final_snapshot     = var.skip_final_snapshot

  db_name                     = var.db_name
  username                    = "dbadmin"
  manage_master_user_password = true
  port                        = 5432

  multi_az               = true
  publicly_accessible    = false
  create_db_subnet_group = true
  subnet_ids             = var.database_subnet_ids
  vpc_security_group_ids = [aws_security_group.rds.id]

  tags = var.tags
}