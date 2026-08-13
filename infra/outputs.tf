output "function_name" {
  description = "Name of the deployed demo Lambda function."
  value       = aws_lambda_function.hello.function_name
}

output "function_url" {
  description = "Public HTTPS endpoint of the hello service - curl this to verify the deploy."
  value       = aws_lambda_function_url.hello.function_url
}

output "log_group_name" {
  description = "CloudWatch log group holding the function's logs (30-day retention by default)."
  value       = aws_cloudwatch_log_group.hello.name
}
