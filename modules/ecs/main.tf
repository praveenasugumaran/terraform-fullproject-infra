# terraform apply -target=aws_service_discovery_private_dns_namespace.internal

#need to run this command to create ns




# ---------------- IAM ------------------

data "aws_iam_policy_document" "ecs_task_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ecs_execution" {
  name               = "${var.env_name}-${var.service_name}-ecs-execution-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_task_assume.json

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_iam_role_policy_attachment" "ecs_execution_policy" {
  role       = aws_iam_role.ecs_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_iam_role_policy_attachment" "ecs_cloudwatch_logs" {
  role       = aws_iam_role.ecs_execution.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchLogsFullAccess"

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_iam_role" "ecs_task" {
  name               = "${var.env_name}-${var.service_name}-ecs-task-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_task_assume.json

  lifecycle {
    prevent_destroy = true
  }
}


resource "aws_iam_role_policy" "ecs_task_ssm" {
  name = "${var.env_name}-${var.service_name}-ecs-task-ssm"
  role = aws_iam_role.ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = [
          "ssmmessages:CreateControlChannel",
          "ssmmessages:CreateDataChannel",
          "ssmmessages:OpenControlChannel",
          "ssmmessages:OpenDataChannel",
          "s3:PutObject",
				  "s3:GetObject",
				  "s3:ListBucket",
				  "elasticfilesystem:ClientMount",
				  "elasticfilesystem:ClientWrite",
          "elasticfilesystem:ClientRootAccess"
        ]
        Resource = "*"
      }
    ]
  })
}

# ---------------- CloudWatch Logs ------------------

resource "aws_cloudwatch_log_group" "ecs_logs" {
  name              = "/ecs/${var.env_name}-${var.service_name}"
  retention_in_days = var.env_name == "staging" ? 1 : 5

  lifecycle {
    prevent_destroy = true
  }

  tags = var.tags
}

# ---------------- Service Discovery (CloudMap) ------------------

resource "aws_service_discovery_service" "this" {
  count = can(var.cloudmap_namespace_id) && var.cloudmap_namespace_id != "" ? 1 : 0

  name = var.service_name

  dns_config {
    namespace_id = var.cloudmap_namespace_id
    dns_records {
      type = "A"
      ttl  = 10
    }
    routing_policy = "MULTIVALUE"
  }

  health_check_custom_config {
    failure_threshold = 1
  }
  lifecycle {
    prevent_destroy = true
  }
}

# ---------------- ECS Task Definition ------------------
# modules/ecs/main.tf  (within aws_ecs_task_definition.this)

# --- locals (put near your other locals) ---
locals {
  # base container
  container_def_base = {
    name  = var.service_name
    image = var.container_image
    portMappings = [{
      containerPort = var.container_port
      protocol      = "tcp"
    }]
    environment = [
      for key, value in var.env_vars_map : { name = key, value = value }
    ]
    secrets = [
      for s in var.secrets_arn_list : { name = s.name, valueFrom = s.arn }
    ]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = "/ecs/${var.env_name}-${var.service_name}"
        awslogs-region        = "ap-south-1"
        awslogs-stream-prefix = "ecs"
      }
    }
    command = length(var.command) > 0 ? var.command : null
  }

  # when EFS is enabled, mount the named volume at /data; otherwise keep an empty list
  container_mount_points = var.efs_enabled ? [{
    sourceVolume  = "redis-data"
    containerPath = var.efs_mount_path
    readOnly      = false
  }] : []

  container_def_with_mount = merge(local.container_def_base, {
    mountPoints = local.container_mount_points
  })
}


resource "aws_ecs_task_definition" "this" {
  family                   = var.service_name
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = aws_iam_role.ecs_execution.arn
  task_role_arn            = aws_iam_role.ecs_task.arn

  # 2) Add EFS volume only if enabled
  dynamic "volume" {
    for_each = var.efs_enabled ? [1] : []
    content {
      name = "redis-data"
      efs_volume_configuration {
        file_system_id          = var.efs_file_system_id
        transit_encryption      = "ENABLED"
        authorization_config {
          access_point_id = var.efs_access_point_id
          iam             = "ENABLED"
        }
      }
    }
  }
  # IMPORTANT: use the merged container with mountPoints (list will be [] if disabled)
  container_definitions = jsonencode([ local.container_def_with_mount ])

  depends_on = [aws_cloudwatch_log_group.ecs_logs]

  lifecycle {
    prevent_destroy = false
  }

  tags = var.tags
}

# ---------------- ECS Service ------------------

resource "aws_ecs_service" "this" {
  name                             = var.service_name
  cluster                          = var.ecs_cluster_name
  launch_type                      = "FARGATE"
  desired_count                    = var.desired_count
  task_definition                  = aws_ecs_task_definition.this.arn
  health_check_grace_period_seconds = var.health_check_grace_period_seconds
  enable_execute_command = true
  platform_version = "LATEST"

  dynamic "service_registries" {
    for_each = can(var.cloudmap_namespace_id) && var.cloudmap_namespace_id != "" ? [1] : []
    content {
      registry_arn   = aws_service_discovery_service.this[0].arn
      container_name = var.service_name
      # Don't include container_port here
    }
  }

  network_configuration {
    subnets         = var.private_subnets
    security_groups = [var.security_group_id]
    assign_public_ip = false
  }

  dynamic "load_balancer" {
    for_each = var.alb_listener_arn != null ? [1] : []
    content {
      target_group_arn = aws_lb_target_group.this[0].arn
      container_name   = var.service_name
      container_port   = var.container_port
    }
  }

  depends_on = [
    aws_lb_listener_rule.this,
    aws_cloudwatch_log_group.ecs_logs
  ]

  lifecycle {
    prevent_destroy = true
  }

  tags = var.tags
}

# ---------------- Auto Scaling ------------------

resource "aws_appautoscaling_target" "service" {
  count              = var.enable_autoscaling ? 1 : 0
  max_capacity       = var.max_capacity
  min_capacity       = var.min_capacity
  resource_id        = "service/${var.ecs_cluster_name}/${aws_ecs_service.this.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_appautoscaling_policy" "cpu" {
  count               = var.enable_autoscaling ? 1 : 0
  name                = "${var.service_name}-cpu-autoscaling"
  policy_type         = "TargetTrackingScaling"
  resource_id         = aws_appautoscaling_target.service[0].resource_id
  scalable_dimension  = aws_appautoscaling_target.service[0].scalable_dimension
  service_namespace   = aws_appautoscaling_target.service[0].service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
    target_value       = var.target_cpu_utilization
    scale_in_cooldown  = 60
    scale_out_cooldown = 60
  }

  lifecycle {
    prevent_destroy = true
  }
}

# ---------------- ALB Target Group ------------------

resource "aws_lb_target_group" "this" {
  count       = var.alb_listener_arn != null ? 1 : 0
  name        = "${var.env_name}-${var.service_name}-tg"
  port        = var.container_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    path                = var.health_check_path
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
    matcher             = "200-399"
  }

  lifecycle {
    prevent_destroy = true
  }

  tags = var.tags
}

# ---------------- ALB Listener Rule ------------------

resource "aws_lb_listener_rule" "this" {
  count        = var.alb_listener_arn != null ? 1 : 0
  listener_arn = var.alb_listener_arn
  priority     = var.listener_priority

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this[0].arn
  }

  condition {
    host_header {
      values = [var.domain_name]
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}

# ---------------- Route53 ------------------

data "aws_route53_zone" "this" {
  count = var.hosted_zone_name != null ? 1 : 0
  name  = var.hosted_zone_name
}

resource "aws_route53_record" "this" {
  count   = var.hosted_zone_name != null ? 1 : 0
  zone_id = data.aws_route53_zone.this[0].zone_id
  name    = var.domain_name
  type    = "A"

  alias {
    name                   = var.alb_dns_name
    zone_id                = var.alb_zone_id
    evaluate_target_health = true
  }

  lifecycle {
    prevent_destroy = false
  }
}


resource "aws_cloudwatch_metric_alarm" "cpu_high" {
  alarm_name          = "${var.env_name}-${var.service_name}-HighCPU"
  count = var.sns_topic_arn != null ? 1 : 0
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  threshold           = 75
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = 60
  statistic           = "Average"
  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = var.service_name
  }
  alarm_description   = "ECS service ${var.service_name} CPU > 75%"
  alarm_actions     = var.sns_topic_arn != null ? [var.sns_topic_arn] : []

  lifecycle {
    prevent_destroy = true
  }

}

resource "aws_cloudwatch_metric_alarm" "memory_high" {
  alarm_name          = "${var.env_name}-${var.service_name}-HighMemory"
  count = var.sns_topic_arn != null ? 1 : 0
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  threshold           = 80
  metric_name         = "MemoryUtilization"
  namespace           = "AWS/ECS"
  period              = 60
  statistic           = "Average"
  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = var.service_name
  }
  alarm_description   = "ECS service ${var.service_name} Memory > 80%"
  alarm_actions     = var.sns_topic_arn != null ? [var.sns_topic_arn] : []

  lifecycle {
    prevent_destroy = true
  }

}


resource "aws_cloudwatch_metric_alarm" "tg_unhealthy_hosts" {
  count               = var.enable_tg_alarm ? 1 : 0
  alarm_name          = "${var.env_name}-${var.service_name}-TGUnhealthyHosts"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  threshold           = 0
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Average"

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
    TargetGroup  = aws_lb_target_group.this[0].arn_suffix
  }

  alarm_description = "ALB target group for ${var.service_name} has unhealthy hosts"
  alarm_actions     = var.sns_topic_arn != null ? [var.sns_topic_arn] : []

  lifecycle {
    prevent_destroy = true
  }
}

