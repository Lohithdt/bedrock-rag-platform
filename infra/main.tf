module "network" {
  source          = "./modules/network"
  name            = var.name
  use_default_vpc = var.use_default_vpc
}

module "service" {
  source = "./modules/ecs-service"

  name               = var.name
  region             = var.region
  image              = var.image
  vpc_id             = module.network.vpc_id
  subnet_ids         = module.network.public_subnet_ids
  allowed_cidr       = var.allowed_cidr
  cpu                = var.cpu
  memory             = var.memory
  log_retention_days = var.log_retention_days

  create_iam_roles   = var.create_iam_roles
  task_role_arn      = var.task_role_arn
  execution_role_arn = var.execution_role_arn

  environment = {
    AWS_REGION     = var.region
    CHAT_MODEL_ID  = var.chat_model_id
    EMBED_MODEL_ID = var.embed_model_id
    RAG_BACKEND    = "local"
  }
}
