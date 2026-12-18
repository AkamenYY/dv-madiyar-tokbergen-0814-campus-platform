terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # State lives in S3 (bucket created once by infra/bootstrap.sh), never in git.
  # bucket is passed at init time:  terraform init -backend-config="bucket=<name>"
  backend "s3" {
    key          = "campus/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project = var.prefix
      Owner   = "Madiyar Tokbergen"
      Course  = "CSS4003"
    }
  }
}
