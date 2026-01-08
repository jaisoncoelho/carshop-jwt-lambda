locals {
  name_prefix = "${var.project}-${var.environment}"
  tags = merge(
    {
      Project     = var.project
      Environment = var.environment
      ManagedBy   = "terraform"
    },
    var.tags
  )
}

# Install dependencies before packaging
resource "null_resource" "lambda_dependencies" {
  triggers = {
    package_json = filemd5("${path.module}/../package.json")
    source_code  = filemd5("${path.module}/../src/jwt-generator.js")
  }

  provisioner "local-exec" {
    command     = "cd ${path.module}/.. && npm install --production"
    interpreter = ["bash", "-c"]
  }
}

# Create zip archive of Lambda function
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = "${path.module}/.."
  output_path = "${path.module}/lambda.zip"
  excludes = [
    "package.json",
    "package-lock.json",
    ".git",
    ".github",
    "infra",
    "README.md",
    ".gitignore",
    "node_modules/.cache",
    "*.md",
    ".terraform",
    "*.tfstate",
    "*.tfstate.*"
  ]

  depends_on = [null_resource.lambda_dependencies]
}

# Lambda execution role
data "aws_iam_policy_document" "lambda_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda_exec" {
  name               = "${local.name_prefix}-exec"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
  tags               = local.tags
}

resource "aws_iam_role_policy_attachment" "lambda_basic" {
  role       = aws_iam_role.lambda_exec.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# CloudWatch log group for Lambda
resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${local.name_prefix}"
  retention_in_days = 14
  tags              = local.tags
}

# Lambda function
resource "aws_lambda_function" "jwt_generator" {
  filename         = data.archive_file.lambda_zip.output_path
  function_name    = local.name_prefix
  role             = aws_iam_role.lambda_exec.arn
  handler          = "src/jwt-generator.handler"
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  runtime          = "nodejs20.x"
  timeout          = 30
  memory_size      = 256

  tags = merge(local.tags, {
    Name = local.name_prefix
  })

  depends_on = [
    aws_cloudwatch_log_group.lambda,
    aws_iam_role_policy_attachment.lambda_basic
  ]
}

