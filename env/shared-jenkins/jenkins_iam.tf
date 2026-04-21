# ── Jenkins CloudWatch-Agent Role ───────────────────────────────────────────────

resource "aws_iam_role" "cw_agent_role" {
  name = "jenkins-cw-agent-role"
  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "cw_agent_attach" {
  role       = aws_iam_role.cw_agent_role.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
}

resource "aws_iam_instance_profile" "cw_agent_profile" {
  name = "jenkins-cw-agent-profile"
  role = aws_iam_role.cw_agent_role.name
  lifecycle {
    prevent_destroy = true
    #prevent_destroy = false
  }
}
