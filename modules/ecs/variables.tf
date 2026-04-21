variable "env_name" {
  type        = string
  description = "The environment prefix (e.g. staging or release) for naming ECS resources"
}


variable "service_name" {
  type = string
}

variable "container_image" {
  type = string
}

variable "container_port" {
  type = number
}

variable "cpu" {
  type = number
}

variable "memory" {
  type = number
}

variable "desired_count" {
  type = number
}

variable "env_vars_map" {
  type    = map(string)
  default = {}
}

variable "secrets_arn_list" {
  type = list(object({
    name = string
    arn  = string
  }))
  default = []
}

variable "domain_name" {
  type = string
}

variable "listener_priority" {
  type = number
}

variable "ecs_cluster_name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "private_subnets" {
  type = list(string)
}

variable "security_group_id" {
  type = string
}

variable "alb_listener_arn" {
  type = string
}

variable "alb_dns_name" {
  type = string
}

variable "alb_zone_id" {
  type = string
}

variable "hosted_zone_name" {
  type = string
}
variable "health_check_path" {
  type    = string
  default = "/"
}
variable "health_check_grace_period_seconds" {
  description = "Seconds to wait after task startup before starting ALB health checks"
  type        = number
  default     = 60
}


variable "enable_autoscaling" {
  type        = bool
  description = "Whether to attach an App Auto Scaling target & policy"
  default     = false
}

variable "min_capacity" {
  type        = number
  description = "Minimum number of tasks when autoscaling is enabled"
  default     = 1
}

variable "max_capacity" {
  type        = number
  description = "Maximum number of tasks when autoscaling is enabled"
  default     = 5
}

variable "target_cpu_utilization" {
  type        = number
  description = "Target average CPU % for CPU‐based scaling"
  default     = 50
}

variable "cloudmap_namespace_id" {
  type    = string
  default = ""
  description = "CloudMap namespace ID for service discovery (optional)"
}


variable "sns_topic_arn" {
  type    = string
  default = null
}

variable "alb_arn_suffix" {
  type    = string
  default = null
}
variable "enable_tg_alarm" {
  type    = bool
  default = false
}


# EFS toggles (multi-line blocks required)

variable "efs_enabled" {
  type    = bool
  default = false
}

variable "efs_file_system_id" {
  type    = string
  default = null
}

variable "efs_access_point_id" {
  type    = string
  default = null
}

variable "efs_mount_path" {
  type    = string
  default = "/data" # redis default
}
variable "command" {
  description = "Override the container command"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags for ECS resources"
  type        = map(string)
}