#VPC
variable "aws_region" {
  description = "AWS region for the Jenkins EC2"
  type        = string
}
variable "name"            { type = string }
variable "vpc_cidr"        { type = string }
variable "public_subnets"  { type = list(string) }
variable "private_subnets" { type = list(string) }
variable "azs"             { type = list(string) }
variable "tags"            { type = map(string) }

#RDS

variable "db_instance_class"     { type = string }
variable "db_allocated_storage"  { type = number }
variable "db_max_storage"        { type = number }
variable "db_multi_az"           { type = bool }
variable "db_backup_retention"   { type = number }
variable "preferred_backup_window" { type = string }
variable "db_monitoring_interval" { type = number }
variable "db_deletion_protection" { type = bool }
variable "db_secret_name"         { type = string }

#ALB 

variable "acm_certificate_arn" {
  description = "ACM certificate ARN for HTTPS"
  type        = string

}

variable "root_domain_acm_arn" {
  description = "ACM certificate ARN for the configured root domain"
  type        = string
}


# ECS

variable "env_name"                       { type = string }
variable "hosted_zone_name"               { type = string }

variable "sts_frontend_domain"            { type = string }
variable "sts_backend_domain"             { type = string }
variable "server_frontend_domain"         { type = string }
variable "server_backend_domain"          { type = string }
variable "imageviewer_frontend_domain"    { type = string }

