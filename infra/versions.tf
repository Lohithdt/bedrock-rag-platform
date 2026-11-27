terraform {
  required_version = ">= 1.8.0" # OpenTofu >= 1.8 (Terraform-compatible)

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
  }

  # Local state by default: lab sandboxes are ephemeral.
  # For a long-lived account, copy backend.tf.example to backend.tf (S3 + KMS).
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "bedrock-rag-platform"
      ManagedBy = "opentofu"
      Env       = var.env
    }
  }
}
