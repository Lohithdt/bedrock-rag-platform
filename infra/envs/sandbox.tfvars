# Skill Builder / lab sandbox profile
region          = "us-east-1"
env             = "sandbox"
image           = "ghcr.io/lohithdt/bedrock-rag-platform:latest"
use_default_vpc = true

# If iam:CreateRole is DENIED in the probe, set false and pass the lab's role ARNs:
create_iam_roles   = true
task_role_arn      = ""
execution_role_arn = ""
