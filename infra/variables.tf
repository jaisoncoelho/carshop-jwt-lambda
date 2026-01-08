variable "project" {
  description = "Project name prefix for resources"
  type        = string
  default     = "carshop-jwt-lambda"
}

variable "environment" {
  description = "Deployment environment (e.g., dev, prod)"
  type        = string
  default     = "prod"
}

variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "jwt_secret_name" {
  description = "Secrets Manager secret name containing the JWT signing key (for future use if Lambda needs direct access)"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Additional resource tags"
  type        = map(string)
  default     = {}
}


