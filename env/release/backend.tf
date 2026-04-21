terraform {
  backend "s3" {
    bucket         = "terraform-statefile"
    key            = "release/terraform.tfstate"    
    region         = "ap-south-1"
    dynamodb_table = "terraform-locks"
    encrypt        = trues
  }
}
