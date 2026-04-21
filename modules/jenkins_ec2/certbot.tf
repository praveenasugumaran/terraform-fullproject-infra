resource "null_resource" "enable_https_certbot" {
  depends_on = [
    aws_route53_record.jenkins_dns,
    aws_route53_record.sonarqube_dns,
    aws_instance.jenkins_ec2
  ]

  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }

  provisioner "remote-exec" {
    connection {
      type        = "ssh"
      user        = "ubuntu"
      private_key = file(var.private_key_path)
      host        = aws_instance.jenkins_ec2.public_ip
    }

    inline = [
      "sleep 60", # 🕐 Give DNS records time to propagate
      "sudo certbot --nginx -d .in -d .in --non-interactive --agree-tos -m admin@.in",
      "sudo nginx -t && sudo systemctl reload nginx"
    ]
  }
}
