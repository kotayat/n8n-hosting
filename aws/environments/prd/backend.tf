# backend.tf
# 
# Terraform state will be stored in S3 for team collaboration and state locking.
# 
# SETUP INSTRUCTIONS:
# 1. Create an S3 bucket for Terraform state:
#    aws s3 mb s3://your-terraform-state-bucket --region ap-northeast-1
# 
# 2. Enable versioning on the bucket:
#    aws s3api put-bucket-versioning \
#      --bucket your-terraform-state-bucket \
#      --versioning-configuration Status=Enabled
# 
# 3. Update the bucket name below to match your bucket.
# 
# For local development, you can comment out this entire block to use local state.

terraform {
  backend "s3" {
    bucket       = "your-terraform-state-bucket" # !! Change this to your bucket name !!
    key          = "n8n/prd/terraform.tfstate"
    region       = "ap-northeast-1"
    use_lockfile = true
  }
}
