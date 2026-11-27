# bedrock-rag-platform

Portfolio repo: RAG API on Amazon Bedrock, deployed to ECS Fargate with OpenTofu.

## Conventions
- IaC: OpenTofu (`tofu`), never `terraform`. Keep code Terraform-compatible.
- Must deploy inside ephemeral AWS Skill Builder lab sandboxes: local state, default VPC,
  IAM roles can be passed in (create_iam_roles=false), no ALB/NAT.
- App: FastAPI + boto3 Converse API. Model IDs come from env vars only.
- CI must stay green: ruff, pytest, tofu fmt/validate, tflint, Gitleaks, Trivy.
- Never commit AWS lab content (AnyCompany data) or credentials.

## Commands
- make install / make test / make run / make probe / make proof
- make up / make ip / make down  (OpenTofu deploy to ECS)
