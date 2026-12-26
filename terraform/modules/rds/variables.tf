variable "private_subnet_ids" {
  description = "Private Subnet CIDR for Gatus infrastructure"
  type        = list(string)
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "sg_ecs" {
  description = "Gatus Security Group for ecs"
  type        = string
}