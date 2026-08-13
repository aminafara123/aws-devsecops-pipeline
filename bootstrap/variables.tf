variable "aws_region" {
  description = "AWS region for regional resources. IAM and the OIDC provider are global, but the deploy policy scopes Lambda/logs ARNs to this region, so it must match var.aws_region in infra/."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name prefix for the resources infra/ deploys. Must match var.project_name in infra/ so the deploy policy's ARN scoping lines up."
  type        = string
  default     = "aws-devsecops-pipeline"
}

variable "github_org" {
  description = "GitHub username or organisation that owns the repository allowed to assume the deploy role. Set this to your own username before applying."
  type        = string
  default     = "aminafara123"
}

variable "github_repo" {
  description = "Name of the GitHub repository allowed to assume the deploy role."
  type        = string
  default     = "aws-devsecops-pipeline"
}

variable "deploy_role_name" {
  description = "Name of the IAM role that GitHub Actions assumes via OIDC."
  type        = string
  default     = "github-actions-deploy"
}
