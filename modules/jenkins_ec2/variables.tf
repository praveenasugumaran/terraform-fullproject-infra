variable "instance_type" {
  description = "EC2 instance type"
  type        = string
}

variable "ami" {
  description = "AMI ID"
  type        = string
}

variable "key_name" {
  description = "AWS Key Pair Name"
  type        = string
}

variable "volume_size" {
  description = "Root volume size in GB"
  type        = number
}

variable "server_name" {
  description = "EC2 Name tag"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for EC2"
  type        = string
}

variable "subnet_id" {
  description = "Public subnet ID for EC2"
  type        = string
}

variable "tags" {
  description = "Tags to apply"
  type        = map(string)
}

variable "private_key_path" {
  description = "Path to PEM private key for SSH"
  type        = string
}

variable "iam_instance_profile" {
  description = "EC2 Instance Profile for CloudWatch-Agent"
  type        = string
  default     = null
}



#DNS 

variable "domain_name" {
  description = "Root domain name (e.g. examplecorp.com)"
  type        = string
}

variable "hosted_zone_id" {
  description = "Route53 Hosted Zone ID for the domain"
  type        = string
}
