provider "aws" {
  region = var.aws_region
}

# 1) Import the staging VPC outputs
data "terraform_remote_state" "staging_net" {
  backend = "s3"
  config = {
    bucket       = "-terraform-statefile"
    key          = "staging/terraform.tfstate"
    region       = "ap-south-1"
    use_lockfile = true
    encrypt      = true
  }
}


# 2) Launch Jenkins in that VPC
module "jenkins_ec2" {
  source           = "../../modules/jenkins_ec2"
  instance_type    = var.instance_type
  ami              = var.ami
  key_name         = var.key_name
  volume_size      = var.volume_size
  server_name      = var.server_name
  iam_instance_profile = aws_iam_instance_profile.cw_agent_profile.name
  
  vpc_id           = data.terraform_remote_state.staging_net.outputs.vpc_id
  subnet_id        = data.terraform_remote_state.staging_net.outputs.public_subnets[0]

  private_key_path = var.private_key_path
  domain_name      = var.domain_name
  hosted_zone_id   = var.hosted_zone_id
  tags             = var.tags
}

resource "aws_sns_topic" "jenkins_alerts" {
  name = "jenkins-metrics-alerts"
  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
}

resource "aws_sns_topic_subscription" "jenkins_email" {
  topic_arn = aws_sns_topic.jenkins_alerts.arn
  protocol  = "email"
  endpoint  = "alerts@example.com"   # your alert email
  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
}
