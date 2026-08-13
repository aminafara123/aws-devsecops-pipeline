# Execution role for the demo Lambda. It can do exactly one thing: write its
# own logs into the one log group created in cloudwatch.tf.

data "aws_iam_policy_document" "lambda_assume" {
  statement {
    sid     = "LambdaService"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda_exec" {
  name               = "${var.project_name}-lambda-exec"
  description        = "Execution role for the hello demo function (logs only)"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

# The ":*" suffix is the standard pattern for log streams inside one specific
# log group - it is not a broad wildcard, so the tfsec wildcard finding is
# suppressed. Note there is deliberately no logs:CreateLogGroup: the group is
# managed by Terraform with explicit retention, and the function must not be
# able to create unmanaged groups.
#tfsec:ignore:aws-iam-no-policy-wildcards
data "aws_iam_policy_document" "lambda_logging" {
  statement {
    sid    = "WriteOwnLogs"
    effect = "Allow"

    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]

    resources = ["${aws_cloudwatch_log_group.hello.arn}:*"]
  }
}

resource "aws_iam_role_policy" "lambda_logging" {
  name   = "${var.project_name}-lambda-logging"
  role   = aws_iam_role.lambda_exec.id
  policy = data.aws_iam_policy_document.lambda_logging.json
}
