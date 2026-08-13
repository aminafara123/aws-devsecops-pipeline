terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
  }

  # State note: the CI runner is ephemeral, so with the default local backend
  # the state produced by `terraform apply` in the deploy workflow is thrown
  # away after each run. That is fine for the FIRST deploy of this demo, but
  # repeat deploys need persistent state. To make the pipeline re-runnable,
  # create an S3 bucket + DynamoDB lock table, uncomment this block, and grant
  # the deploy role s3:Get/Put/ListObject on the state key plus DynamoDB
  # locking permissions (see README "Design decisions").
  #
  # backend "s3" {
  #   bucket         = "your-terraform-state-bucket"
  #   key            = "aws-devsecops-pipeline/infra.tfstate"
  #   region         = "us-east-1"
  #   dynamodb_table = "terraform-locks"
  #   encrypt        = true
  # }
}
