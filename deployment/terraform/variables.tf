variable "project_name" {
  description = "Project name"
  type        = string
  default     = "medpharm-erp"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "aws_region" {
  description = "AWS deployment region"
  type        = string
  default     = "ap-south-2"
}
variable "my_ip" {
  description = "Allowed public IPv4 CIDR for SSH access"
  type        = string
}
variable "key_name" {
  description = "EC2 SSH key pair name"
  type        = string
  default     = "medpharm-ec2-key"
}