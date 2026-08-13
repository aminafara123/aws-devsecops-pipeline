# The demo service: a single Python Lambda that returns a JSON document with
# the deployed version and a timestamp, exposed through a Lambda Function URL.

locals {
  function_name = "${var.project_name}-hello"
}

data "archive_file" "hello" {
  type        = "zip"
  source_file = "${path.module}/src/handler.py"
  output_path = "${path.module}/build/hello.zip"
}

# Suppressed tfsec finding, with reasons:
# - X-Ray tracing adds cost and IAM surface for zero value on a hello endpoint.
#tfsec:ignore:aws-lambda-enable-tracing
resource "aws_lambda_function" "hello" {
  function_name = local.function_name
  description   = "DevSecOps pipeline demo: returns version and timestamp as JSON"
  role          = aws_iam_role.lambda_exec.arn
  runtime       = "python3.12"
  handler       = "handler.lambda_handler"
  architectures = ["arm64"]
  memory_size   = 128
  timeout       = 10

  filename         = data.archive_file.hello.output_path
  source_code_hash = data.archive_file.hello.output_base64sha256

  environment {
    variables = {
      APP_VERSION = var.app_version
    }
  }

  # Ensure the log group (with its 30-day retention) exists before the first
  # invocation, so Lambda never auto-creates a never-expiring group itself.
  depends_on = [aws_cloudwatch_log_group.hello]
}

# Public entry point for the demo.
#
# authorization_type = "NONE" is a deliberate, documented choice: this endpoint
# serves a static hello JSON, takes no input, stores no data, and touches no
# secrets, so anonymous invocation is an acceptable risk for a portfolio demo.
# For a real service I would use auth_type "AWS_IAM", or put API Gateway or
# CloudFront + WAF in front with a proper authorizer. See README
# "Design decisions".
resource "aws_lambda_function_url" "hello" {
  function_name      = aws_lambda_function.hello.function_name
  authorization_type = "NONE"
}

# A Function URL with auth NONE still needs an explicit resource-based policy
# allowing anonymous InvokeFunctionUrl - the console adds this silently, but
# Terraform must do it explicitly. tfsec asks for a source ARN; a public URL
# has no caller ARN by definition, hence the suppression (see comment above
# aws_lambda_function_url for why public is acceptable here).
#tfsec:ignore:aws-lambda-restrict-source-arn
resource "aws_lambda_permission" "public_url" {
  statement_id           = "AllowPublicFunctionUrlInvoke"
  action                 = "lambda:InvokeFunctionUrl"
  function_name          = aws_lambda_function.hello.function_name
  principal              = "*"
  function_url_auth_type = "NONE"
}
