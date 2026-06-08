# provider.tf
provider "aws" {
  region = "ap-northeast-1"
  default_tags {
    tags = {
      Environment = "prd"
    }
  }
}

terraform {
  required_version = ">= 1.12.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
