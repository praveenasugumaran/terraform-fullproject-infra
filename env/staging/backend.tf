terraform {
  backend "s3" {
    bucket         = "-terraform-statefile"
    key            = "staging/terraform.tfstate"    # ← note “staging/…”
    region         = "ap-south-1"
    dynamodb_table = "terraform-locks"
    encrypt        = true
  }
}
