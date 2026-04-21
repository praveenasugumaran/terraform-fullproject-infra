
output "vpc_id" {
  description = "ID of the VPC created by the vpc module"
  value       = module.vpc.vpc_id
}

output "public_subnets" {
  description = "List of public subnet IDs"
  value       = module.vpc.public_subnets
}

output "private_subnets" {
  description = "List of private subnet IDs"
  value       = module.vpc.private_subnets
}


output "db_endpoint" {
  description = "JDBC endpoint for the staging RDS instance"
  value       = module.rds.db_instance_endpoint
}



// ─── ALB Outputs ─────────────────────────────────────────────────
output "alb_arn" {
  description = "The ARN of the staging ALB"
  value       = module.alb.alb_arn
}

output "https_listener_arn" {
  description = "HTTPS listener ARN for the staging ALB"
  value       = module.alb.https_listener_arn
}

output "alb_dns_name" {
  description = "DNS name of the staging ALB"
  value       = module.alb.alb_dns_name
}

output "alb_zone_id" {
  description = "Route53 zone ID for the staging ALB"
  value       = module.alb.alb_zone_id
}

output "sns_topic_arn" {
  value = aws_sns_topic.alerts.arn
}