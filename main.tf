module "network" {
  source = "./modules/network"

  name_prefix          = local.name_prefix
  vpc_cidr             = var.vpc_cidr
  availability_zones   = var.availability_zones
  private_subnet_cidrs = var.private_subnet_cidrs
}

module "security" {
  source = "./modules/security"

  name_prefix               = local.name_prefix
  cloudtrail_retention_days = var.cloudtrail_retention_days
}

module "data" {
  source = "./modules/data"

  name_prefix = local.name_prefix
  kms_key_arn = module.security.kms_data_key_arn
}

module "messaging" {
  source = "./modules/messaging"

  name_prefix         = local.name_prefix
  kms_key_arn         = module.security.kms_data_key_arn
  ses_sender_identity = var.ses_sender_identity
}

module "auth" {
  source = "./modules/auth"

  name_prefix = local.name_prefix
}

module "compute" {
  source = "./modules/compute"

  name_prefix                = local.name_prefix
  runtime                    = var.lambda_runtime
  source_dir                 = local.lambda_source_dir
  subnet_ids                 = module.network.private_subnet_ids
  security_group_id          = module.network.lambda_security_group_id
  kms_key_arn                = module.security.kms_data_key_arn
  queue_arn                  = module.messaging.queue_arn
  queue_url                  = module.messaging.queue_url
  table_name                 = module.data.table_name
  table_arn                  = module.data.table_arn
  topic_arn                  = module.messaging.topic_arn
  ses_from_address           = module.messaging.ses_sender_identity
  ses_configuration_set_name = module.messaging.ses_configuration_set_name
  ses_identity_arn           = module.messaging.ses_identity_arn
  ses_configuration_set_arn  = module.messaging.ses_configuration_set_arn
  log_retention_days         = var.log_retention_days
}

module "waf" {
  source = "./modules/waf"

  name_prefix = local.name_prefix
  rate_limit  = var.waf_rate_limit

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }
}

module "api" {
  source = "./modules/api"

  name_prefix                  = local.name_prefix
  stage_name                   = var.api_stage_name
  throttling_rate_limit        = var.api_throttling_rate_limit
  throttling_burst_limit       = var.api_throttling_burst_limit
  user_pool_arn                = module.auth.user_pool_arn
  reclamos_invoke_arn          = module.compute.functions["reclamos"].invoke_arn
  reportes_invoke_arn          = module.compute.functions["reportes"].invoke_arn
  control_plazos_invoke_arn    = module.compute.functions["control_plazos"].invoke_arn
  reclamos_function_name       = module.compute.functions["reclamos"].name
  reportes_function_name       = module.compute.functions["reportes"].name
  control_plazos_function_name = module.compute.functions["control_plazos"].name
  waf_web_acl_arn              = module.waf.regional_acl_arn
  log_retention_days           = var.log_retention_days
  kms_key_arn                  = module.security.kms_data_key_arn
}

module "edge" {
  source = "./modules/edge"

  name_prefix         = local.name_prefix
  kms_key_arn         = module.security.kms_data_key_arn
  waf_web_acl_arn     = module.waf.cloudfront_acl_arn
  frontend_source_dir = local.frontend_source_dir
  price_class         = var.cloudfront_price_class
}

module "observability" {
  source = "./modules/observability"

  name_prefix           = local.name_prefix
  api_name              = module.api.rest_api_name
  api_stage_name        = module.api.stage_name
  lambda_function_names = module.compute.lambda_names
  queue_name            = module.messaging.queue_name
  dlq_name              = module.messaging.dlq_name
  alarm_topic_arn       = module.messaging.topic_arn
}

module "backup" {
  source = "./modules/backup"

  name_prefix    = local.name_prefix
  kms_key_arn    = module.security.kms_data_key_arn
  table_arn      = module.data.table_arn
  retention_days = var.backup_retention_days

  providers = {
    aws    = aws
    aws.dr = aws.dr
  }
}

resource "aws_sns_topic_subscription" "notificaciones" {
  topic_arn = module.messaging.topic_arn
  protocol  = "lambda"
  endpoint  = module.compute.functions["notificaciones"].arn
}

resource "aws_lambda_permission" "sns_notificaciones" {
  statement_id  = "AllowInvokeFromSns"
  action        = "lambda:InvokeFunction"
  function_name = module.compute.functions["notificaciones"].name
  principal     = "sns.amazonaws.com"
  source_arn    = module.messaging.topic_arn
}

resource "aws_sns_topic_subscription" "soporte_email" {
  count = var.support_email == "" ? 0 : 1

  topic_arn = module.messaging.topic_arn
  protocol  = "email"
  endpoint  = var.support_email
}
