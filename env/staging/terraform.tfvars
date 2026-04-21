# ---- Networking ----
vpc_cidr        = "10.0.0.0/16"

# Availability Zones (must exist in your chosen region)
azs             = ["ap-south-1a", "ap-south-1b", "ap-south-1c"]

# Public & private subnets (match your VPC CIDR and AZ layout)
public_subnets  = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
private_subnets = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]

# ---- AWS / Region / DNS ----
aws_region          = "ap-south-1"
hosted_zone_name    = ".com"           # note the trailing dot for Route53 zones

# ---- ACM / TLS ----
acm_certificate_arn = "arn:aws:acm:ap-south-1:123456789012:certificate/01234567-89ab-cdef-0123-456789abcdef"
_com_acm_arn = "arn:aws:acm:ap-south-1:123456789012:certificate/abcdef01-2345-6789-abcd-ef0123456789"

# ---- App / Env naming ----
env_name = "staging"
name     = "-staging"                          # project or stack name for resource naming

# ---- Domains (adjust to your zone) ----
server_frontend_domain      = "serverstaging..com"
server_backend_domain       = "serverstaging-api..com"
sts_frontend_domain         = "stsstaging..com"
sts_backend_domain          = "stsstaging-api..com"
imageviewer_frontend_domain = "imageviewerstaging..com"

# ---- RDS / Database ----
db_instance_class        = "db.t3.medium"
db_allocated_storage     = 20                   # in GB
db_max_storage           = 100                  # autoscaling max (GB) if enabled in module
db_backup_retention      = 7                    # in days
preferred_backup_window  = "03:00-04:00"        # UTC window, format HH:MM-HH:MM
db_monitoring_interval   = 60                   # seconds, set 0 to disable
db_multi_az              = false
db_deletion_protection   = true

# Name of a Secrets Manager secret (or SSM parameter) your module expects for DB creds
db_secret_name           = "example-staging-db-secret"

# ---- Tags ----
tags = {
  Project   = ""
  Environment = "staging"
  Owner       = "Praveena"
  ManagedBy   = "terraform"
}
