# CarShop JWT Lambda

AWS Lambda function that generates JWT tokens for CarShop Manager users of type USER.

## Overview

This Lambda function is invoked by the Express HMAC Proxy to generate JWT tokens for client users. It receives user information (userId, email) and a JWT secret, then generates a signed JWT token with the following claims:

- `sub`: User ID
- `email`: User email
- `role`: Always set to 'USER'
- `iat`: Issued at timestamp
- `exp`: Expiration timestamp (1 hour from issuance)
- `jti`: Unique token ID

## Prerequisites

- Node.js 20.x
- AWS CLI configured with appropriate credentials
- Terraform >= 1.6.0
- IAM permissions to create Lambda functions, IAM roles, and CloudWatch log groups

## Local Development

### Install Dependencies

```bash
npm install
```

### Testing Locally

You can test the Lambda function locally using the AWS SAM CLI or by creating a simple test script:

```javascript
const handler = require('./src/jwt-generator').handler;

const event = {
  userId: '123',
  email: 'user@example.com',
  jwtSecret: 'your-secret-key'
};

handler(event)
  .then(result => console.log(JSON.parse(result.body)))
  .catch(console.error);
```

## Terraform State Backend Setup

This project uses an S3 backend for Terraform state management with DynamoDB for state locking. Before deploying, ensure the following resources exist in your AWS account:

**Required AWS Resources:**
- **S3 Bucket**: `postech-terraform-state` (in `us-east-1`)
- **DynamoDB Table**: `terraform-state-lock` (in `us-east-1`)

**Setup Commands:**
```bash
# Create S3 bucket for Terraform state
aws s3api create-bucket \
  --bucket postech-terraform-state \
  --region us-east-1

# Enable versioning on the bucket
aws s3api put-bucket-versioning \
  --bucket postech-terraform-state \
  --versioning-configuration Status=Enabled

# Enable encryption
aws s3api put-bucket-encryption \
  --bucket postech-terraform-state \
  --server-side-encryption-configuration '{
    "Rules": [{
      "ApplyServerSideEncryptionByDefault": {
        "SSEAlgorithm": "AES256"
      }
    }]
  }'

# Create DynamoDB table for state locking
aws dynamodb create-table \
  --table-name terraform-state-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region us-east-1
```

**Note**: These resources are shared between `carshop-jwt-lambda` and `express-hmac-proxy` repositories. Only create them once.

## Deployment

### Manual Deployment with Terraform

1. Navigate to the infrastructure directory:
   ```bash
   cd infra
   ```

2. Initialize Terraform:
   ```bash
   terraform init
   ```

3. Review the deployment plan:
   ```bash
   terraform plan
   ```

4. Apply the configuration:
   ```bash
   terraform apply
   ```

5. Get the Lambda function name and ARN:
   ```bash
   terraform output lambda_function_name
   terraform output lambda_function_arn
   ```

### Automated Deployment with GitHub Actions

The repository includes a GitHub Actions workflow (`.github/workflows/deploy.yml`) that automatically deploys the Lambda function when changes are pushed to the `main` branch.

**Required GitHub Secrets:**
- `AWS_ACCESS_KEY_ID`: AWS access key with deployment permissions
- `AWS_SECRET_ACCESS_KEY`: AWS secret access key

## Configuration

### Terraform Variables

Edit `infra/variables.tf` or pass variables via command line:

- `project`: Project name prefix (default: `carshop-jwt-lambda`)
- `environment`: Deployment environment (default: `prod`)
- `region`: AWS region (default: `us-east-1`)
- `jwt_secret_name`: Secrets Manager secret name (optional, for future use)
- `tags`: Additional resource tags

### Example: Custom Environment

```bash
cd infra
terraform apply \
  -var="environment=dev" \
  -var="region=us-west-2"
```

## Integration with Express Proxy

The Express HMAC Proxy invokes this Lambda function when a client requests authentication via `POST /auth/:cpf`. The proxy:

1. Looks up the client by CPF
2. Retrieves the JWT secret from AWS Secrets Manager
3. Invokes this Lambda function with `userId`, `email`, and `jwtSecret`
4. Returns the JWT token to the client

### Required IAM Permissions

The Express proxy ECS task role needs permission to invoke this Lambda function:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "lambda:InvokeFunction",
      "Resource": "arn:aws:lambda:REGION:ACCOUNT_ID:function:carshop-jwt-lambda-prod"
    }
  ]
}
```

## Lambda Function Details

- **Runtime**: Node.js 20.x
- **Memory**: 256 MB
- **Timeout**: 30 seconds
- **Handler**: `src/jwt-generator.handler`
- **Dependencies**: `jsonwebtoken@^9.0.2`

## Input Event Format

```json
{
  "userId": "string",
  "email": "string",
  "jwtSecret": "string"
}
```

## Output Format

```json
{
  "statusCode": 200,
  "body": {
    "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
    "expires_in": 3600,
    "token_type": "Bearer"
  }
}
```

## Error Handling

The Lambda function returns appropriate HTTP status codes:

- `400`: Missing required fields (userId, email, or jwtSecret)
- `500`: Internal server error (e.g., JWT signing failure)

## Monitoring

Lambda logs are automatically sent to CloudWatch Logs:

- **Log Group**: `/aws/lambda/carshop-jwt-lambda-prod`
- **Retention**: 14 days

View logs:
```bash
aws logs tail /aws/lambda/carshop-jwt-lambda-prod --follow
```

## Security Considerations

- The JWT secret is passed as a parameter in the event payload (not stored in Lambda)
- Lambda execution role has minimal permissions (only CloudWatch Logs)
- Secrets should be managed via AWS Secrets Manager
- JWT tokens expire after 1 hour

## License

ISC


