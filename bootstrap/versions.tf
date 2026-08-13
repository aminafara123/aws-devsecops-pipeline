terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Local state is fine here: this stack is applied exactly once, by a human,
  # from their own machine, and it rarely changes. If you prefer remote state,
  # uncomment and adjust the backend below, then run `terraform init -migrate-state`.
  #
  # backend "s3" {
  #   bucket         = "your-terraform-state-bucket"
  #   key            = "aws-devsecops-pipeline/bootstrap.tfstate"
  #   region         = "us-east-1"
  #   dynamodb_table = "terraform-locks"
  #   encrypt        = true
  # }
}
