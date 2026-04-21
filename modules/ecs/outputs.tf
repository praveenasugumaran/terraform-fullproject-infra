output "service_name" {
  value = aws_ecs_service.this.name
}

output "task_definition_arn" {
  value = aws_ecs_task_definition.this.arn
}

# modules/ecs/outputs.tf
output "target_group_arn" {
  value = length(aws_lb_target_group.this) > 0 ? aws_lb_target_group.this[0].arn : null
}



