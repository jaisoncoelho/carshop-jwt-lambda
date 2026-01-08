output "lambda_function_name" {
  description = "Name of the Lambda function"
  value       = aws_lambda_function.jwt_generator.function_name
}

output "lambda_function_arn" {
  description = "ARN of the Lambda function"
  value       = aws_lambda_function.jwt_generator.arn
}

output "lambda_execution_role_arn" {
  description = "ARN of the Lambda execution IAM role"
  value       = aws_iam_role.lambda_exec.arn
}


