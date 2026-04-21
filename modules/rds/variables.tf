variable "name" {
  description = "Identifier for the RDS instance"
  type        = string
}

variable "db_name" {
  description = "Initial database name"
  type        = string
  
}

variable "engine" {
  description = "Database engine"
  type        = string
  
}

variable "engine_version" {
  description = "Version of the DB engine"
  type        = string
  
}

variable "instance_class" {
  description = "RDS instance type"
  type        = string
  
}

variable "allocated_storage" {
  description = "Initial allocated storage (in GB)"
  type        = number
  
}

variable "max_allocated_storage" {
  description = "Maximum allocated storage (autoscaling limit in GB)"
  type        = number
  
}

variable "port" {
  description = "Port for the database"
  type        = number
  default     = 5432
}

variable "vpc_id" {
  description = "VPC ID where RDS will be deployed"
  type        = string
}

variable "private_subnet_ids" {
  description = "List of private subnets for RDS subnet group"
  type        = list(string)
}

variable "allowed_cidr_blocks" {
  description = "CIDR blocks allowed to access RDS"
  type        = list(string)
}

variable "multi_az" {
  description = "Whether to enable Multi-AZ deployment"
  type        = bool
  
}

variable "backup_retention" {
  description = "Number of days to retain automated backups"
  type        = number
  
}

variable "preferred_backup_window" {
  description = "Preferred backup time window (UTC)"
  type        = string
  
}

variable "monitoring_interval" {
  description = "Monitoring interval in seconds (0 to disable)"
  type        = number
  
}

variable "deletion_protection" {
  description = "Whether to enable deletion protection"
  type        = bool
  
}

variable "secret_name" {
  description = "Secrets Manager secret name to retrieve DB credentials"
  type        = string
}

variable "log_exports" {
  description = "List of log types to export to CloudWatch"
  type        = list(string)
  default     = ["postgresql", "upgrade"]
}

variable "tags" {
  description = "Tags to apply to RDS resources"
  type        = map(string)
}
