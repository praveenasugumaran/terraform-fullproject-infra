variable "aws_region" {
  description = "AWS region for the Jenkins EC2"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for Jenkins"
  type        = string
}

variable "ami" {
  description = "AMI ID to use for the Jenkins server"
  type        = string
}

variable "key_name" {
  description = "Name of the AWS key pair for SSH"
  type        = string
}

variable "volume_size" {
  description = "Root EBS volume size (GB)"
  type        = number
}

variable "server_name" {
  description = "Name tag for the Jenkins EC2 instance"
  type        = string
}

variable "private_key_path" {
  description = "Local path to PEM file for SSH provisions"
  type        = string
}

variable "domain_name" {
  description = "Root domain (e.g. examplecorp.com) for Route53 records"
  type        = string
}

variable "hosted_zone_id" {
  description = "Route53 Hosted Zone ID"
  type        = string
}

variable "tags" {
  description = "Map of tags to apply to Jenkins resources"
  type        = map(string)
}
