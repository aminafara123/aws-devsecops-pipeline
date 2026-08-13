variable "aws_region" {
  description = "AWS region to deploy the demo service into. Must match var.aws_region in bootstrap/ (the deploy policy scopes ARNs to that region). me-central-1 (UAE) also works; us-east-1 is the default for free-tier friendliness."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name prefix for all resources. Must match var.project_name in bootstrap/ so the deploy role's permissions apply."
  type        = string
  default     = "aws-devsecops-pipeline"
}

variable "app_version" {
  description = "Version string the hello endpoint reports, injected as a Lambda environment variable."
  type        = string
  default     = "1.0.0"
}

variable "log_retention_days" {
  description = "CloudWatch log retention for the function's log group, in days."
  type        = number
  default     = 30
}
