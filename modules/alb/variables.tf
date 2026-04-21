variable "public_subnets" {
  description = "List of public subnet IDs for ALB"
  type        = list(string)
}

variable "security_group_id" {
  description = "Security group for the ALB"
  type        = string
}

variable "acm_certificate_arn" {
  description = "ACM certificate ARN for HTTPS"
  type        = string
}


variable "name_prefix" {
  description = "Prefix to use for all ALB resources (e.g. staging, release)"
  type        = string
}

variable "additional_certificate_arns" {
  description = "Additional ACM certificates to attach to the HTTPS listener"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags for resources"
  type        = map(string)
}