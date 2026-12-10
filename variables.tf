variable "region" {
  description = "AWS region to deploy the EKS platform"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Deployment environment name (e.g., dev, staging, prod)"
  type        = string
  default     = "prod"
}

variable "project_name" {
  description = "Project identifier used for consistent resource tagging"
  type        = string
  default     = "eks-platform"
}

variable "cluster_name" {
  description = "Name of the Amazon EKS cluster"
  type        = string
  default     = "eks-prod-cluster"
}

variable "vpc_name" {
  description = "Name of the VPC"
  type        = string
  default     = "eks-prod-vpc"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnets" {
  description = "CIDR blocks for public subnets (ALB and NAT Gateway)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_app_subnets" {
  description = "CIDR blocks for private application subnets (EKS worker nodes)"
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.11.0/24"]
}

variable "private_db_subnets" {
  description = "CIDR blocks for isolated private database subnets (Multi-AZ RDS)"
  type        = list(string)
  default     = ["10.0.20.0/24", "10.0.21.0/24"]
}

variable "db_identifier" {
  description = "Identifier for the Multi-AZ RDS PostgreSQL instance"
  type        = string
  default     = "eks-prod-postgres"
}

variable "db_name" {
  description = "Initial database name created in RDS"
  type        = string
  default     = "appdb"
}


variable "eks_public_access_cidrs" {
  description = "List of CIDR blocks allowed to access the public EKS API endpoint"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}