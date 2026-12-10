variable "cluster_name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "region" {
  type = string
}

variable "lb_controller_role_arn" {
  type = string
}

variable "tags" {
  description = "Default tags applied to ALBs and target groups created by the controller"
  type        = map(string)
  default     = {}
}