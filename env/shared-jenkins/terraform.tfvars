# ---- AWS / Region ----
aws_region = "ap-south-1" 

# ---- EC2 / Jenkins host ----
ami            = "ami-06b6e5225d1db5f46"  
instance_type  = "t2.large"
server_name    = "jenkins-server"

# ---- SSH access ----
key_name         = "example-jenkins-key"           
private_key_path = "~/.ssh/example-jenkins.pem" 

# ---- Storage ----
volume_size = 50  

# ---- DNS / Route53 ----
domain_name    = ".in"        
hosted_zone_id = "ZEXAMPLE1234567"    


# ---- Tags ----
tags = {
  Project     = ""
  Environment = "shared-jenkins"
}
