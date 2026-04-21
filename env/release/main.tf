provider "aws" {
  region = var.aws_region
}

#VPC 


module "vpc" {
  source          = "../../modules/vpc"
  name            = var.name
  vpc_cidr        = var.vpc_cidr
  public_subnets  = var.public_subnets
  private_subnets = var.private_subnets
  azs             = var.azs
  tags            = var.tags
}

#RDS 

module "rds" {
  source              = "../../modules/rds"
  name                = "-release-db"                         # terraform identifier
  db_name             = ""
  engine              = "postgres"
  engine_version      = "17.7"
  instance_class      = var.db_instance_class                
  allocated_storage   = var.db_allocated_storage
  max_allocated_storage = var.db_max_storage

  vpc_id              = module.vpc.vpc_id
  private_subnet_ids  = module.vpc.private_subnets
  allowed_cidr_blocks = ["10.0.0.0/16"]

  multi_az                  = var.db_multi_az
  backup_retention          = var.db_backup_retention
  preferred_backup_window   = var.preferred_backup_window
  monitoring_interval       = var.db_monitoring_interval
  deletion_protection       = var.db_deletion_protection
  secret_name               = var.db_secret_name

  tags = var.tags

}


# ALB 

resource "aws_security_group" "alb_sg" {
  name        = "-release-alb-sg"
  description = "Allow HTTPS inbound traffic"
  vpc_id      = module.vpc.vpc_id
  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = var.tags
}


module "alb" {
  source              = "../../modules/alb"
  name_prefix        = "-release"
  public_subnets      = module.vpc.public_subnets
  security_group_id   = aws_security_group.alb_sg.id
  acm_certificate_arn = var.acm_certificate_arn

  additional_certificate_arns = [
    var._com_acm_arn
  ]

  tags = var.tags

}

// ─── Security Group for Redis ────────────────────────────────────────
# ECS tasks SG (for use by both ECS and Redis)
resource "aws_security_group" "ecs_tasks" {
  name        = "-release-ecs-tasks-sg"
  vpc_id      = module.vpc.vpc_id
  description = "Allow ALB to ECS and ECS to Redis/RDS"
  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  ingress {
    from_port       = 0
    to_port         = 65535
    protocol        = "tcp"
    security_groups = [aws_security_group.alb_sg.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = var.tags
}

resource "aws_security_group_rule" "ecs_self_reference" {
  type                     = "ingress"
  from_port                = 8000
  to_port                  = 8000
  protocol                 = "tcp"
  security_group_id        = aws_security_group.ecs_tasks.id
  source_security_group_id = aws_security_group.ecs_tasks.id
  description              = "Allow ECS tasks in same SG to communicate on port 8000"
}

# Redis SG
resource "aws_security_group" "redis_sg" {
  name        = "${var.env_name}-redis-sg"
  description = "Allow ECS tasks to connect on Redis port 6379"
  vpc_id      = module.vpc.vpc_id
  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  ingress {
    from_port       = 6379
    to_port         = 6379
    protocol        = "tcp"
    security_groups = [aws_security_group.ecs_tasks.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = var.tags
}

# ── SG: allow NFS from the Redis task SG only ─────────────────────────
resource "aws_security_group" "redis_efs_sg" {
  name        = "${var.env_name}-redis-efs-sg"
  description = "Allow NFS from Redis ECS task"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port       = 2049
    to_port         = 2049
    protocol        = "tcp"
    security_groups = [aws_security_group.redis_sg.id] # ONLY Redis tasks may mount
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = var.tags
}

# ── EFS FS + Access Point ─────────────────────────────────────────────
resource "aws_efs_file_system" "redis" {
  creation_token = "${var.env_name}-redis-efs"
  encrypted      = true
  performance_mode = "generalPurpose"
  throughput_mode  = "bursting"

  lifecycle_policy {
    transition_to_ia = "AFTER_30_DAYS"
  }

  tags = merge(var.tags, { Name = "${var.env_name}-redis-efs" })
}

# Create a mount target in each private subnet
resource "aws_efs_mount_target" "redis" {
  count          = length(module.vpc.private_subnets)
  file_system_id = aws_efs_file_system.redis.id
  subnet_id      = module.vpc.private_subnets[count.index]
  security_groups = [aws_security_group.redis_efs_sg.id]
}

# Access Point with redis user/group (uid/gid 999 is default in redis:alpine)
resource "aws_efs_access_point" "redis" {
  file_system_id = aws_efs_file_system.redis.id

  posix_user {
    uid = 999
    gid = 999
  }

  root_directory {
    path = "/redisdata"
    creation_info {
      owner_uid   = 999
      owner_gid   = 999
      permissions = "0755"
    }
  }

  tags = merge(var.tags, { Name = "${var.env_name}-redis-efs-ap" })
}


#ECS

resource "aws_ecs_cluster" "main" {
  name = "-release"
  
  setting {
    name  = "containerInsights"
    value = "disabled"
  }

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
  tags = var.tags
}

// ─── Remote‐state for shared infra outputs ─────────────────────────────
data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket       = "-terraform-statefile"
    key          = "release/terraform.tfstate"    
    region       = "ap-south-1"
    use_lockfile = true
    encrypt      = true
  }
}


data "aws_secretsmanager_secret_version" "backend" {
  secret_id = "-Fargate-secrets-release"
}

locals {
  backend_secrets = jsondecode(data.aws_secretsmanager_secret_version.backend.secret_string)
}

#–– Redis (ECS Fargate)
module "redis" {
  source             = "../../modules/ecs"
  env_name           = var.env_name
  service_name       = "redis"
  container_image    = "redis:alpine"
  container_port     = 6379
  cpu                = 256
  memory             = 512
  desired_count      = 1

  # EFS only here
  efs_enabled         = true
  efs_file_system_id  = aws_efs_file_system.redis.id
  efs_access_point_id = aws_efs_access_point.redis.id
  efs_mount_path      = "/data"

  enable_autoscaling = false
  min_capacity       = null
  max_capacity       = null
  target_cpu_utilization = null

  # No ALB / DNS for internal-only service
  domain_name        = null
  listener_priority  = null
  alb_listener_arn   = null
  alb_dns_name       = null
  alb_zone_id        = null
  hosted_zone_name   = null

  ecs_cluster_name   = aws_ecs_cluster.main.name
  vpc_id             = module.vpc.vpc_id
  private_subnets    = module.vpc.private_subnets
  security_group_id  = aws_security_group.redis_sg.id

  env_vars_map       = {}
  secrets_arn_list   = []

  cloudmap_namespace_id = aws_service_discovery_private_dns_namespace.internal.id

  tags = var.tags

}


resource "aws_sns_topic" "alerts" {
  name = "-elb-ecs-release"

  lifecycle {
    prevent_destroy = true
  }
  tags = var.tags
}



resource "aws_sns_topic_subscription" "email_alert_1" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = ""  

  lifecycle {
    prevent_destroy = true
  }
}
resource "aws_sns_topic_subscription" "email_alert_2" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = "" 

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_sns_topic_subscription" "email_alert_3" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = "" 

  lifecycle {
    prevent_destroy = true
  }
}

#–– STS Frontend
module "sts_frontend" {
  source           = "../../modules/ecs"
  env_name       = var.env_name
  service_name     = "sts-frontend"
  container_image  = "123456789012.dkr.ecr.ap-south-1.amazonaws.com/sts-frontend-release:latest"
  container_port   = 8082
  cpu                = 256
  memory             = 512
  desired_count         = 1
  sns_topic_arn     = aws_sns_topic.alerts.arn
  alb_arn_suffix    = module.alb.alb_arn_suffix
  enable_tg_alarm   = true

  # Turn on autoscaling
  enable_autoscaling    = true
  min_capacity          = 1
  max_capacity          = 5
  target_cpu_utilization = 75


  env_vars_map     = {}
  secrets_arn_list = []

  domain_name       = var.sts_frontend_domain
  listener_priority = 1

  ecs_cluster_name  = aws_ecs_cluster.main.name
  vpc_id            = module.vpc.vpc_id
  private_subnets   = module.vpc.private_subnets
  security_group_id = aws_security_group.ecs_tasks.id
  alb_listener_arn  = module.alb.https_listener_arn
  alb_dns_name      = module.alb.alb_dns_name
  alb_zone_id       = module.alb.alb_zone_id

  hosted_zone_name  = var.hosted_zone_name

  tags = var.tags
}

#–– STS Backend
module "sts_backend" {
  source           = "../../modules/ecs"
  env_name       = var.env_name
  service_name     = "sts-backend"
  container_image  = "123456789012.dkr.ecr.ap-south-1.amazonaws.com/sts-backend-release:latest"
  container_port   = 8000
  cpu                = 512
  memory             = 1024
  health_check_grace_period_seconds = 300
  desired_count         = 1
  sns_topic_arn     = aws_sns_topic.alerts.arn
  alb_arn_suffix    = module.alb.alb_arn_suffix
  enable_tg_alarm   = true

  # Turn on autoscaling
  enable_autoscaling    = true
  min_capacity          = 1
  max_capacity          = 5
  target_cpu_utilization = 75

  env_vars_map = {
    ALLOWED_HOSTS = "*,127.0.0.1,localhost,teleradiology..com,teleradiology-api..com,server-api.com"
    CORS_ALLOWED_ORIGINS         = "https://teleradiology..com,https://imageviewer..com"
    SERVER_SIDE_BACKEND_DOMAIN   = "https://server-api..com/api"
    CACHE_TTL                    = "600"
    REDIS_HOST                   = "redis.internal"
    REDIS_PORT                   = "6379"
    REDIS_DB                     = "1"
    REDIS_DB_2                   = "2"
    LINK_VALIDITY_MINUTES        = "4320"
    EMAIL_HOST                   = "smtp.gmail.com"
    EMAIL_PORT                   = "587"
    EMAIL_USE_TLS                = "True"
    FRONTEND_DOMAIN              = "https://teleradiology..com"
    BASE_URL                     = "https://teleradiology-api..com/api"
    IMAGEVIEWER_DOMAIN           = "https://imageviewer..com"
    SHOWCASE_APP_DOMAIN          = "https://.com/"
    DEBUG                        = "False"

    AWS_ACCESS_KEY_ID            = local.backend_secrets["AWS_ACCESS_KEY_ID"]
    AWS_SECRET_ACCESS_KEY        = local.backend_secrets["AWS_SECRET_ACCESS_KEY"]
    AWS_REGION                   = local.backend_secrets["AWS_REGION"]
    AWS_STORAGE_BUCKET_NAME      = local.backend_secrets["AWS_STORAGE_BUCKET_NAME"]
    SECRET_KEY                   = local.backend_secrets["SECRET_KEY"]
    ACCESS_TOKEN_LIFETIME        = local.backend_secrets["ACCESS_TOKEN_LIFETIME"]
    REFRESH_TOKEN_LIFETIME       = local.backend_secrets["REFRESH_TOKEN_LIFETIME"]
    DATABASE_NAME                = local.backend_secrets["DATABASE_NAME"]
    DATABASE_USER                = local.backend_secrets["DATABASE_USER"]
    DATABASE_PASSWORD            = local.backend_secrets["DATABASE_PASSWORD"]
    DATABASE_HOST                = local.backend_secrets["DATABASE_HOST"]
    DATABASE_PORT                = local.backend_secrets["DATABASE_PORT"]
    EMAIL_HOST_USER              = local.backend_secrets["EMAIL_HOST_USER"]
    EMAIL_HOST_PASSWORD          = local.backend_secrets["EMAIL_HOST_PASSWORD"]
  }

  domain_name       = var.sts_backend_domain
  listener_priority = 2

  ecs_cluster_name  = aws_ecs_cluster.main.name
  health_check_path = "/api/health/"
  vpc_id            = module.vpc.vpc_id
  private_subnets   = module.vpc.private_subnets
  security_group_id = aws_security_group.ecs_tasks.id
  alb_listener_arn  = module.alb.https_listener_arn
  alb_dns_name      = module.alb.alb_dns_name
  alb_zone_id       = module.alb.alb_zone_id

  hosted_zone_name  = var.hosted_zone_name
  cloudmap_namespace_id = aws_service_discovery_private_dns_namespace.internal.id

  tags = var.tags
}

# –– Celery Worker
module "sts_celery_worker" {
  source           = "../../modules/ecs"
  env_name         = var.env_name
  service_name     = "sts-celery-worker"
  container_image  = "123456789012.dkr.ecr.ap-south-1.amazonaws.com/sts-backend-release:latest"
  cpu              = 512
  memory           = 1024
  desired_count    = 1
  container_port = 3000


  # Worker doesn’t need ALB
  alb_listener_arn  = null
  alb_dns_name      = null
  alb_zone_id       = null
  hosted_zone_name  = null
  domain_name       = null
  listener_priority = null
  health_check_path = null

  vpc_id            = module.vpc.vpc_id
  private_subnets   = module.vpc.private_subnets
  security_group_id = aws_security_group.ecs_tasks.id
  ecs_cluster_name  = aws_ecs_cluster.main.name

  env_vars_map = {
    CORS_ALLOWED_ORIGINS         = "https://teleradiology..com,https://imageviewer..com"
    SERVER_SIDE_BACKEND_DOMAIN   = "https://server-api..com/api"
    CACHE_TTL                    = "600"
    REDIS_HOST                   = "redis.internal"
    REDIS_PORT                   = "6379"
    REDIS_DB                     = "1"
    REDIS_DB_2                   = "2"
    LINK_VALIDITY_MINUTES        = "4320"
    EMAIL_HOST                   = "smtp.gmail.com"
    EMAIL_PORT                   = "587"
    EMAIL_USE_TLS                = "True"
    FRONTEND_DOMAIN              = "https://teleradiology..com"
    BASE_URL                     = "https://teleradiology-api..com/api"
    IMAGEVIEWER_DOMAIN           = "https://imageviewer..com"

    AWS_ACCESS_KEY_ID            = local.backend_secrets["AWS_ACCESS_KEY_ID"]
    AWS_SECRET_ACCESS_KEY        = local.backend_secrets["AWS_SECRET_ACCESS_KEY"]
    AWS_REGION                   = local.backend_secrets["AWS_REGION"]
    AWS_STORAGE_BUCKET_NAME      = local.backend_secrets["AWS_STORAGE_BUCKET_NAME"]
    SECRET_KEY                   = local.backend_secrets["SECRET_KEY"]
    ACCESS_TOKEN_LIFETIME        = local.backend_secrets["ACCESS_TOKEN_LIFETIME"]
    REFRESH_TOKEN_LIFETIME       = local.backend_secrets["REFRESH_TOKEN_LIFETIME"]
    DATABASE_NAME                = local.backend_secrets["DATABASE_NAME"]
    DATABASE_USER                = local.backend_secrets["DATABASE_USER"]
    DATABASE_PASSWORD            = local.backend_secrets["DATABASE_PASSWORD"]
    DATABASE_HOST                = local.backend_secrets["DATABASE_HOST"]
    DATABASE_PORT                = local.backend_secrets["DATABASE_PORT"]
    EMAIL_HOST_USER              = local.backend_secrets["EMAIL_HOST_USER"]
    EMAIL_HOST_PASSWORD          = local.backend_secrets["EMAIL_HOST_PASSWORD"]
  }

  # Override command so this container runs Celery worker
  command = ["sh", "-c", "poetry run celery -A teleRadiology worker -l info --pool=solo"]

  tags = var.tags
}


#–– Server Frontend
module "server_frontend" {
  source           = "../../modules/ecs"
  env_name       = var.env_name
  service_name     = "server-frontend"
  container_image  = "123456789012.dkr.ecr.ap-south-1.amazonaws.com/server-frontend-release:latest"
  container_port   = 8083
  cpu                = 256
  memory             = 512
  desired_count         = 1
  sns_topic_arn     = aws_sns_topic.alerts.arn
  alb_arn_suffix    = module.alb.alb_arn_suffix
  enable_tg_alarm   = true

  # Turn on autoscaling
  enable_autoscaling    = true
  min_capacity          = 1
  max_capacity          = 5
  target_cpu_utilization = 75
  env_vars_map     = {}
  secrets_arn_list = []

  domain_name       = var.server_frontend_domain
  listener_priority = 3

  ecs_cluster_name  = aws_ecs_cluster.main.name
  vpc_id            = module.vpc.vpc_id
  private_subnets   = module.vpc.private_subnets
  security_group_id = aws_security_group.ecs_tasks.id
  alb_listener_arn  = module.alb.https_listener_arn
  alb_dns_name      = module.alb.alb_dns_name
  alb_zone_id       = module.alb.alb_zone_id

  hosted_zone_name  = var.hosted_zone_name

  tags = var.tags
}

#–– Server Backend
module "server_backend" {
  source           = "../../modules/ecs"
  env_name       = var.env_name
  service_name     = "server-backend"
  container_image  = "123456789012.dkr.ecr.ap-south-1.amazonaws.com/server-backend-release:latest"
  container_port   = 8084
  cpu                = 512
  memory             = 1024
  health_check_grace_period_seconds = 800
  desired_count         = 1
  sns_topic_arn     = aws_sns_topic.alerts.arn
  alb_arn_suffix    = module.alb.alb_arn_suffix
  enable_tg_alarm   = true

  # Turn on autoscaling
  enable_autoscaling    = true
  min_capacity          = 1
  max_capacity          = 5
  target_cpu_utilization = 75

  env_vars_map = {
  CORS_ALLOWED_ORIGINS     = "https://server..com, https://teleradiology..com"
  DB_NAME                  = ""
  DB_HOST                  = "-release-db.cj2iqcyoqcjo.ap-south-1.rds.amazonaws.com"
  DB_PORT                  = "5432"
  LINK_VALIDITY_MINUTES   = "4320"
  EMAIL_HOST              = "smtp.gmail.com"
  EMAIL_PORT              = "587"
  EMAIL_USE_TLS           = "True"
  SUPERUSER_NAME          = ""
  SUPERUSER_ROLE          = "superuser"
  STS_FRONTEND_DOMAIN     = ""
  FRONTEND_DOMAIN         = ""

  DJANGO_SECRET_KEY       = local.backend_secrets["DJANGO_SECRET_KEY"]
  DB_USER                 = local.backend_secrets["DB_USER"]
  DB_PASSWORD             = local.backend_secrets["DB_PASSWORD"]
  EMAIL_HOST_USER         = local.backend_secrets["EMAIL_HOST_USER"]
  EMAIL_HOST_PASSWORD     = local.backend_secrets["EMAIL_HOST_PASSWORD"]
  SUPERUSER_EMAIL         = local.backend_secrets["SUPERUSER_EMAIL"]
  SUPERUSER_PASSWORD      = local.backend_secrets["SUPERUSER_PASSWORD"]
  AWS_ACCESS_KEY_ID       = local.backend_secrets["AWS_ACCESS_KEY_ID"]
  AWS_SECRET_ACCESS_KEY   = local.backend_secrets["AWS_SECRET_ACCESS_KEY"]
  AWS_REGION              = local.backend_secrets["AWS_REGION"]
  AWS_STORAGE_BUCKET_NAME = local.backend_secrets["AWS_STORAGE_BUCKET_NAME"]
}

  domain_name       = var.server_backend_domain
  listener_priority = 4

  ecs_cluster_name  = aws_ecs_cluster.main.name
  health_check_path = "/api/health/"
  vpc_id            = module.vpc.vpc_id
  private_subnets   = module.vpc.private_subnets
  security_group_id = aws_security_group.ecs_tasks.id
  alb_listener_arn  = module.alb.https_listener_arn
  alb_dns_name      = module.alb.alb_dns_name
  alb_zone_id       = module.alb.alb_zone_id

  hosted_zone_name  = var.hosted_zone_name

  tags = var.tags
}

#–– ImageViewer Frontend
module "imageviewer_frontend" {
  source           = "../../modules/ecs"
  env_name       = var.env_name
  service_name     = "imageviewer-frontend"
  container_image  = "123456789012.dkr.ecr.ap-south-1.amazonaws.com/imageviewer-sts-release:latest"
  container_port   = 8081
  cpu                = 256
  memory             = 512
  desired_count         = 1
  sns_topic_arn     = aws_sns_topic.alerts.arn
  alb_arn_suffix    = module.alb.alb_arn_suffix
  enable_tg_alarm   = true

  # Turn on autoscaling
  enable_autoscaling    = true
  min_capacity          = 1
  max_capacity          = 5
  target_cpu_utilization = 75
  env_vars_map     = {}
  secrets_arn_list = []

  domain_name       = var.imageviewer_frontend_domain
  listener_priority = 5

  ecs_cluster_name  = aws_ecs_cluster.main.name
  vpc_id            = module.vpc.vpc_id
  private_subnets   = module.vpc.private_subnets
  security_group_id = aws_security_group.ecs_tasks.id
  alb_listener_arn  = module.alb.https_listener_arn
  alb_dns_name      = module.alb.alb_dns_name
  alb_zone_id       = module.alb.alb_zone_id

  hosted_zone_name  = var.hosted_zone_name

  tags = var.tags
}


resource "aws_service_discovery_private_dns_namespace" "internal" {
  name        = "internal"
  description = "Private namespace for ECS services"
  vpc         = module.vpc.vpc_id
  
  lifecycle {
    prevent_destroy = true
  }

  tags = var.tags

}


module "" {
  source            = "../../modules/ecs"
  env_name          = var.env_name
  service_name      = "-main"

  container_image   = "123456789012.dkr.ecr.ap-south-1.amazonaws.com/-main-release:latest"
  container_port    = 8080

  cpu               = 256
  memory            = 512
  desired_count     = 1

  enable_autoscaling     = false
  min_capacity           = 1
  max_capacity           = 2
  target_cpu_utilization = 75

  env_vars_map      = {
    
  }
  secrets_arn_list  = []

  domain_name       = ".com"
  listener_priority = 10   # must not clash

  ecs_cluster_name  = aws_ecs_cluster.main.name
  vpc_id            = module.vpc.vpc_id
  private_subnets   = module.vpc.private_subnets
  security_group_id = aws_security_group.ecs_tasks.id

  alb_listener_arn  = module.alb.https_listener_arn
  alb_dns_name      = module.alb.alb_dns_name
  alb_zone_id       = module.alb.alb_zone_id

  hosted_zone_name  = ".com"

  tags = var.tags
}

module "_backend" {
  source           = "../../modules/ecs"
  env_name         = var.env_name
  service_name     = "-backend"

  container_image  = "123456789012.dkr.ecr.ap-south-1.amazonaws.com/-backend-release:latest"
  container_port   = 3000

  cpu              = 256
  memory           = 512
  desired_count    = 1

  enable_autoscaling     = false
  min_capacity           = 1
  max_capacity           = 2
  target_cpu_utilization = 75

  # Environment variables (if needed)
  env_vars_map = {}
  secrets_arn_list = []

  domain_name       = "api.com"
  listener_priority = 11   # Must not clash with 10 used by frontend

  ecs_cluster_name  = aws_ecs_cluster.main.name
  vpc_id            = module.vpc.vpc_id
  private_subnets   = module.vpc.private_subnets
  security_group_id = aws_security_group.ecs_tasks.id

  alb_listener_arn  = module.alb.https_listener_arn
  alb_dns_name      = module.alb.alb_dns_name
  alb_zone_id       = module.alb.alb_zone_id

  hosted_zone_name  = ".com"

  health_check_path = "/health"

  tags = var.tags
}
