output "jenkins_public_ip" {
  value = module.jenkins_ec2.jenkins_public_ip
}

output "ssh_access" {
  value = module.jenkins_ec2.ssh_access
}
