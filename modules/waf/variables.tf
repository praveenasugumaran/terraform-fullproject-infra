variable "alb_arn" {
  description = "ALB ARN"
  type        = string
}

variable "name_prefix" {
  description = "Environment prefix"
  type        = string
}

variable "log_retention_days" {
  description = "CloudWatch log retention"
  type        = number
}

variable "tags" {
  type = map(string)
}