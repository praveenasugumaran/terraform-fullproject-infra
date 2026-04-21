output "db_instance_endpoint" {
  value = aws_db_instance.this.endpoint
}

output "db_instance_identifier" {
  value = aws_db_instance.this.id
}

output "rds_security_group_id" {
  value = aws_security_group.rds_sg.id
}

output "monitoring_role_arn" {
  value = aws_iam_role.rds_monitoring.arn
}

output "db_identifier" {
  description = "The RDS DB instance identifier"
  value       = aws_db_instance.this.id
}
