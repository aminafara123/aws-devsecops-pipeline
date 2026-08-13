# IAM role assumed by GitHub Actions through OIDC, plus its least-privilege
# deploy policy. The policy is scoped to exactly what infra/ manages: one
# Lambda function, its execution role, and its CloudWatch log group.

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition

  # ARN patterns for everything infra/ creates. Prefix scoping with
  # "${var.project_name}-*" is as narrow as Terraform-managed names allow
  # without hardcoding every individual resource name here.
  lambda_function_arns = [
    "arn:${local.partition}:lambda:${var.aws_region}:${local.account_id}:function:${var.project_name}-*",
  ]

  lambda_role_arns = [
    "arn:${local.partition}:iam::${local.account_id}:role/${var.project_name}-*",
  ]

  # Both forms: the log group itself and its log streams (":*" suffix).
  log_group_arns = [
    "arn:${local.partition}:logs:${var.aws_region}:${local.account_id}:log-group:/aws/lambda/${var.project_name}-*",
    "arn:${local.partition}:logs:${var.aws_region}:${local.account_id}:log-group:/aws/lambda/${var.project_name}-*:*",
  ]
}

# Trust policy: only workflows in one specific GitHub repository can assume
# this role, and only with tokens minted for AWS STS. No secrets involved.
data "aws_iam_policy_document" "github_trust" {
  statement {
    sid     = "GitHubActionsOIDC"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    # The token must have been requested for STS federation...
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # ...and must originate from this exact repository (any branch or ref).
    # Hardening option: change ":*" to ":ref:refs/heads/main" so only pushes
    # to main can assume the role (see README "What I'd add next").
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_org}/${var.github_repo}:*"]
    }
  }
}

resource "aws_iam_role" "github_actions_deploy" {
  name                 = var.deploy_role_name
  description          = "Assumed by GitHub Actions via OIDC to run terraform apply on infra/"
  assume_role_policy   = data.aws_iam_policy_document.github_trust.json
  max_session_duration = 3600 # one hour is plenty for a terraform apply
}

# tfsec flags any "*" inside IAM resource ARNs. The wildcards below are
# deliberate prefix scoping ("${var.project_name}-*") on single-account demo
# resources, which is the practical least-privilege floor for names that
# Terraform generates. Each statement carries its own justification.
#tfsec:ignore:aws-iam-no-policy-wildcards
data "aws_iam_policy_document" "deploy" {

  # Lambda: full lifecycle of the demo function only. Terraform needs the
  # read calls (Get*/List*) on refresh and the write calls on apply/destroy.
  statement {
    sid    = "LambdaManage"
    effect = "Allow"

    actions = [
      "lambda:AddPermission",
      "lambda:CreateFunction",
      "lambda:CreateFunctionUrlConfig",
      "lambda:DeleteFunction",
      "lambda:DeleteFunctionUrlConfig",
      "lambda:GetFunction",
      "lambda:GetFunctionCodeSigningConfig",
      "lambda:GetFunctionConfiguration",
      "lambda:GetFunctionUrlConfig",
      "lambda:GetPolicy",
      "lambda:ListTags",
      "lambda:ListVersionsByFunction",
      "lambda:RemovePermission",
      "lambda:TagResource",
      "lambda:UntagResource",
      "lambda:UpdateFunctionCode",
      "lambda:UpdateFunctionConfiguration",
      "lambda:UpdateFunctionUrlConfig",
    ]

    resources = local.lambda_function_arns
  }

  # IAM: manage only the Lambda execution role that infra/ creates
  # (prefix-scoped). No user, group, or policy administration anywhere else.
  statement {
    sid    = "LambdaExecRoleManage"
    effect = "Allow"

    actions = [
      "iam:AttachRolePolicy",
      "iam:CreateRole",
      "iam:DeleteRole",
      "iam:DeleteRolePolicy",
      "iam:DetachRolePolicy",
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:ListAttachedRolePolicies",
      "iam:ListInstanceProfilesForRole",
      "iam:ListRolePolicies",
      "iam:PutRolePolicy",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:UpdateAssumeRolePolicy",
    ]

    resources = local.lambda_role_arns
  }

  # PassRole is the sharp edge of any deploy role: unscoped, it would let the
  # pipeline hand ANY role in the account to ANY service. It is restricted to
  # the demo execution role, and only when passed to the Lambda service.
  statement {
    sid       = "PassLambdaExecRoleToLambdaOnly"
    effect    = "Allow"
    actions   = ["iam:PassRole"]
    resources = local.lambda_role_arns

    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["lambda.amazonaws.com"]
    }
  }

  # CloudWatch Logs: create/delete the demo function's log group and manage
  # its 30-day retention and tags. Scoped to /aws/lambda/<project>-*.
  statement {
    sid    = "LogsManage"
    effect = "Allow"

    actions = [
      "logs:CreateLogGroup",
      "logs:DeleteLogGroup",
      "logs:ListTagsForResource",
      "logs:PutRetentionPolicy",
      "logs:TagResource",
      "logs:UntagResource",
    ]

    resources = local.log_group_arns
  }

  # DescribeLogGroups is a list-style call Terraform issues on every refresh.
  # It cannot be usefully scoped to a name prefix in the request, so it is
  # limited to log-group metadata in this account/region (read-only).
  statement {
    sid       = "LogsDescribe"
    effect    = "Allow"
    actions   = ["logs:DescribeLogGroups"]
    resources = ["arn:${local.partition}:logs:${var.aws_region}:${local.account_id}:log-group:*"]
  }
}

resource "aws_iam_policy" "deploy" {
  name        = "${var.deploy_role_name}-policy"
  description = "Least-privilege deploy permissions, scoped to the resources infra/ manages"
  policy      = data.aws_iam_policy_document.deploy.json
}

resource "aws_iam_role_policy_attachment" "deploy" {
  role       = aws_iam_role.github_actions_deploy.name
  policy_arn = aws_iam_policy.deploy.arn
}
