variable "region" {
  type    = string
  default = "us-east-1"
}

variable "env" {
  type    = string
  default = "dev"
}

variable "name" {
  type    = string
  default = "bedrock-rag"
}

variable "image" {
  description = "Container image, e.g. ghcr.io/lohithdt/bedrock-rag-platform:latest (public, so no ECR needed)"
  type        = string
}

variable "use_default_vpc" {
  description = "Reuse the account's default VPC (works in most lab sandboxes). Set false to create a new VPC."
  type        = bool
  default     = true
}

variable "allowed_cidr" {
  description = "CIDR allowed to reach the service port. Lock this to your IP."
  type        = string
  default     = "0.0.0.0/0"
}

variable "create_iam_roles" {
  description = "Create task/execution roles. Set false in sandboxes that block iam:CreateRole and pass existing ARNs."
  type        = bool
  default     = true
}

variable "task_role_arn" {
  type    = string
  default = ""
}

variable "execution_role_arn" {
  type    = string
  default = ""
}

variable "chat_model_id" {
  type    = string
  default = "amazon.nova-lite-v1:0"
}

variable "embed_model_id" {
  type    = string
  default = "amazon.titan-embed-text-v2:0"
}

variable "cpu" {
  type    = number
  default = 512
}

variable "memory" {
  type    = number
  default = 1024
}

variable "log_retention_days" {
  type    = number
  default = 7
}
