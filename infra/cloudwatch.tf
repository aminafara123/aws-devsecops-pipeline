# Log group for the demo function, created explicitly so retention is bounded
# (Lambda's auto-created groups default to "never expire").
#
# tfsec suppression: log data here is hello-endpoint invocations only - the
# default SSE encryption CloudWatch Logs applies is sufficient; a customer
# managed KMS key would add cost and key-policy complexity for no benefit.
#tfsec:ignore:aws-cloudwatch-log-group-customer-key
resource "aws_cloudwatch_log_group" "hello" {
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = var.log_retention_days
}
