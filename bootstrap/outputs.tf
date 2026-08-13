output "deploy_role_arn" {
  description = "ARN of the deploy role. Paste this into the GitHub repository variable AWS_ROLE_ARN (Settings -> Secrets and variables -> Actions -> Variables)."
  value       = aws_iam_role.github_actions_deploy.arn
}

output "oidc_provider_arn" {
  description = "ARN of the GitHub Actions OIDC identity provider in this account."
  value       = aws_iam_openid_connect_provider.github.arn
}

output "trusted_repository" {
  description = "The only GitHub repository whose workflows can assume the deploy role."
  value       = "${var.github_org}/${var.github_repo}"
}
