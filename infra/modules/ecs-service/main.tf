variable "name" { type = string }
variable "region" { type = string }
variable "image" { type = string }
variable "vpc_id" { type = string }
variable "subnet_ids" { type = list(string) }
variable "allowed_cidr" { type = string }
variable "cpu" { type = number }
variable "memory" { type = number }
variable "log_retention_days" { type = number }
variable "create_iam_roles" { type = bool }
variable "task_role_arn" { type = string }
variable "execution_role_arn" { type = string }
variable "environment" { type = map(string) }
variable "container_port" {
  type    = number
  default = 8000
}

data "aws_caller_identity" "me" {}
data "aws_partition" "p" {}

locals {
  task_role_arn      = var.create_iam_roles ? aws_iam_role.task[0].arn : var.task_role_arn
  execution_role_arn = var.create_iam_roles ? aws_iam_role.execution[0].arn : var.execution_role_arn
}

# ---------------- IAM (least privilege) ----------------
data "aws_iam_policy_document" "ecs_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "execution" {
  count              = var.create_iam_roles ? 1 : 0
  name               = "${var.name}-exec"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

resource "aws_iam_role_policy_attachment" "execution" {
  count      = var.create_iam_roles ? 1 : 0
  role       = aws_iam_role.execution[0].name
  policy_arn = "arn:${data.aws_partition.p.partition}:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role" "task" {
  count              = var.create_iam_roles ? 1 : 0
  name               = "${var.name}-task"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

data "aws_iam_policy_document" "bedrock_invoke" {
  statement {
    sid     = "InvokeOnlyConfiguredModels"
    actions = ["bedrock:InvokeModel"] # Converse API is authorised by InvokeModel
    resources = [
      "arn:${data.aws_partition.p.partition}:bedrock:${var.region}::foundation-model/${var.environment["CHAT_MODEL_ID"]}",
      "arn:${data.aws_partition.p.partition}:bedrock:${var.region}::foundation-model/${var.environment["EMBED_MODEL_ID"]}",
    ]
  }
}

resource "aws_iam_role_policy" "task_bedrock" {
  count  = var.create_iam_roles ? 1 : 0
  name   = "bedrock-invoke"
  role   = aws_iam_role.task[0].id
  policy = data.aws_iam_policy_document.bedrock_invoke.json
}

# ---------------- Logs ----------------
resource "aws_cloudwatch_log_group" "this" {
  name              = "/ecs/${var.name}"
  retention_in_days = var.log_retention_days
}

# ---------------- Network ----------------
resource "aws_security_group" "svc" {
  name_prefix = "${var.name}-svc-"
  vpc_id      = var.vpc_id
  description = "RAG API"

  ingress {
    description = "API"
    from_port   = var.container_port
    to_port     = var.container_port
    protocol    = "tcp"
    cidr_blocks = [var.allowed_cidr]
  }

  egress {
    description = "Bedrock + image pull over HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle {
    create_before_destroy = true
  }
}

# ---------------- ECS ----------------
resource "aws_ecs_cluster" "this" {
  name = "${var.name}-cluster"
  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

resource "aws_ecs_task_definition" "this" {
  family                   = var.name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = local.execution_role_arn
  task_role_arn            = local.task_role_arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([{
    name                   = "api"
    image                  = var.image
    essential              = true
    readonlyRootFilesystem = false
    portMappings           = [{ containerPort = var.container_port, protocol = "tcp" }]
    environment            = [for k, v in var.environment : { name = k, value = v }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.this.name
        awslogs-region        = var.region
        awslogs-stream-prefix = "api"
      }
    }
  }])
}

resource "aws_ecs_service" "this" {
  name            = "${var.name}-svc"
  cluster         = aws_ecs_cluster.this.id
  task_definition = aws_ecs_task_definition.this.arn
  desired_count   = 1
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = var.subnet_ids
    security_groups  = [aws_security_group.svc.id]
    assign_public_ip = true # no NAT/ALB: keeps sandbox cost and permissions minimal
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  wait_for_steady_state = true
}

output "cluster_name" { value = aws_ecs_cluster.this.name }
output "service_name" { value = aws_ecs_service.this.name }
output "log_group" { value = aws_cloudwatch_log_group.this.name }
