# File: modules/jenkins_ec2/dns.tf

resource "aws_route53_record" "jenkins_dns" {
  zone_id = var.hosted_zone_id
  name    = "jenkins.${var.domain_name}"
  type    = "A"
  ttl     = 300
  records = [aws_eip.jenkins_eip.public_ip]

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
}

resource "aws_route53_record" "sonarqube_dns" {
  zone_id = var.hosted_zone_id
  name    = "sonarqube.${var.domain_name}"
  type    = "A"
  ttl     = 300
  records = [aws_eip.jenkins_eip.public_ip]

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
}

