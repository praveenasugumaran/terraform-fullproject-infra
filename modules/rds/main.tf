data "aws_secretsmanager_secret_version" "db" {
  secret_id = var.secret_name
}

locals {
  db_credentials = jsondecode(data.aws_secretsmanager_secret_version.db.secret_string)
}


resource "aws_db_subnet_group" "this" {
  name       = "${var.name}-subnet-group"
  subnet_ids = var.private_subnet_ids
  tags       = var.tags
  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
}

resource "aws_security_group" "rds_sg" {
  name   = "${var.name}-rds-sg"
  vpc_id = var.vpc_id

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  ingress {
    from_port   = var.port
    to_port     = var.port
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = var.tags
}

resource "aws_iam_role" "rds_monitoring" {
  name = "${var.name}-rds-monitoring-role"

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Principal = {
          Service = "monitoring.rds.amazonaws.com"
        },
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "rds_monitoring_attach" {
  role       = aws_iam_role.rds_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
}


resource "aws_db_instance" "this" {
  identifier                    = var.name
  apply_immediately             = true
  db_name                       = var.db_name
  engine                        = var.engine
  engine_version                = var.engine_version
  instance_class                = var.instance_class
  allocated_storage             = var.allocated_storage
  max_allocated_storage         = var.max_allocated_storage
  storage_type                  = "gp3"
  storage_encrypted             = true

  username                      = local.db_credentials["username"]
  password                      = local.db_credentials["password"]

  db_subnet_group_name          = aws_db_subnet_group.this.name
  vpc_security_group_ids        = [aws_security_group.rds_sg.id]
  publicly_accessible           = false
  multi_az                      = var.multi_az

  backup_retention_period       = var.backup_retention
  # preferred_backup_window is not supported for aws_db_instance in some older AWS providers
  # Remove or comment out to avoid unsupported argument error
  # preferred_backup_window     = var.preferred_backup_window
  final_snapshot_identifier     = "${var.name}-final-${formatdate("YYYYMMDD-HHmm", timestamp())}"
  skip_final_snapshot           = false

  monitoring_interval           = var.monitoring_interval
  monitoring_role_arn           = aws_iam_role.rds_monitoring.arn

  performance_insights_enabled  = true
  enabled_cloudwatch_logs_exports = var.log_exports

  deletion_protection           = var.deletion_protection
  auto_minor_version_upgrade    = true

  tags = var.tags

  # ───────────────────────────────
  # Prevent accidental RDS deletion
  # ───────────────────────────────
  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
}

resource "aws_cloudwatch_log_group" "rds_postgresql" {
  name              = "/aws/rds/instance/${var.name}/postgresql"
  retention_in_days = 7  # change to 30 if you want 1-month logs

  lifecycle {
    prevent_destroy = true
  }
}
