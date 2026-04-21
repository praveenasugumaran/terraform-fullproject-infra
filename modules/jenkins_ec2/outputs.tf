output "jenkins_public_ip" {
  value = aws_instance.jenkins_ec2.public_ip
}

output "eip" {
  value = aws_eip.jenkins_eip.public_ip
}

output "ssh_access" {
  value = "ubuntu@${aws_instance.jenkins_ec2.public_ip}"
}

