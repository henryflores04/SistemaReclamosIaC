data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_region" "current" {}

locals {
  common_env = {
    LOG_LEVEL = "INFO"
  }

  functions = {
    reclamos = {
      suffix      = "reclamos"
      description = "Registra el reclamo y lo deja en la cola SQS (5.7)."
      handler     = "index.lambda_handler"
      memory      = 256
      timeout     = 10
      env = {
        COLA_URL   = var.queue_url
        DIAS_PLAZO = "15"
      }
    }

    reportes = {
      suffix      = "reportes"
      description = "Consultas del ciudadano y reportes del gestor, solo lectura (5.8)."
      handler     = "index.lambda_handler"
      memory      = 256
      timeout     = 15
      env = {
        TABLA = var.table_name
      }
    }

    control_plazos = {
      suffix      = "control-plazos"
      description = "Busca reclamos por vencer y publica avisos en SNS (5.9)."
      handler     = "index.lambda_handler"
      memory      = 256
      timeout     = 60
      env = {
        TABLA    = var.table_name
        TEMA_ARN = var.topic_arn
      }
    }

    procesamiento = {
      suffix      = "procesamiento"
      description = "Lee la cola y guarda el reclamo en DynamoDB de forma idempotente (5.11)."
      handler     = "index.lambda_handler"
      memory      = 512
      timeout     = 30
      env = {
        TABLA = var.table_name
      }
    }

    notificaciones = {
      suffix      = "notificaciones"
      description = "Arma y envía los correos del sistema por SES (5.15)."
      handler     = "index.lambda_handler"
      memory      = 256
      timeout     = 20
      env = {
        REMITENTE     = var.ses_from_address
        CONFIGURACION = var.ses_configuration_set_name
      }
    }
  }

  log_group_arn = {
    for key, fn in local.functions : key => join("", [
      "arn:${data.aws_partition.current.partition}:logs:${data.aws_region.current.name}:",
      "${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/",
      "${var.name_prefix}-${fn.suffix}",
    ])
  }
}

data "archive_file" "this" {
  for_each = local.functions

  type        = "zip"
  source_dir  = "${var.source_dir}/${each.key}"
  output_path = "${path.module}/builds/${each.key}.zip"
}

data "aws_iam_policy_document" "lambda_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  for_each = local.functions

  name               = "${var.name_prefix}-${each.value.suffix}-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

resource "aws_iam_role_policy_attachment" "vpc_access" {
  for_each = local.functions

  role       = aws_iam_role.this[each.key].name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_iam_role_policy_attachment" "xray" {
  for_each = local.functions

  role       = aws_iam_role.this[each.key].name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AWSXRayDaemonWriteAccess"
}

data "aws_iam_policy_document" "reclamos" {
  statement {
    sid       = "EnviarMensajesALaCola"
    actions   = ["sqs:SendMessage", "sqs:GetQueueAttributes"]
    resources = [var.queue_arn]
  }

  statement {
    sid       = "CifrarMensajes"
    actions   = ["kms:GenerateDataKey", "kms:Decrypt"]
    resources = [var.kms_key_arn]
  }

  statement {
    sid       = "EscribirLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${local.log_group_arn["reclamos"]}:*"]
  }
}

resource "aws_iam_role_policy" "reclamos" {
  name   = "permisos-minimos"
  role   = aws_iam_role.this["reclamos"].id
  policy = data.aws_iam_policy_document.reclamos.json
}

data "aws_iam_policy_document" "reportes" {
  statement {
    sid     = "LeerTablaEIndices"
    actions = ["dynamodb:GetItem", "dynamodb:Query", "dynamodb:Scan", "dynamodb:BatchGetItem"]
    resources = [
      var.table_arn,
      "${var.table_arn}/index/*",
    ]
  }

  statement {
    sid       = "DescifrarDatos"
    actions   = ["kms:Decrypt"]
    resources = [var.kms_key_arn]
  }

  statement {
    sid       = "EscribirLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${local.log_group_arn["reportes"]}:*"]
  }
}

resource "aws_iam_role_policy" "reportes" {
  name   = "permisos-minimos"
  role   = aws_iam_role.this["reportes"].id
  policy = data.aws_iam_policy_document.reportes.json
}

data "aws_iam_policy_document" "control_plazos" {
  statement {
    sid     = "ConsultarYAvisarPlazos"
    actions = ["dynamodb:Query", "dynamodb:GetItem", "dynamodb:UpdateItem", "dynamodb:ConditionCheckItem"]
    resources = [
      var.table_arn,
      "${var.table_arn}/index/*",
    ]
  }

  statement {
    sid       = "PublicarAvisos"
    actions   = ["sns:Publish"]
    resources = [var.topic_arn]
  }

  statement {
    sid       = "CifrarYDescifrar"
    actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
    resources = [var.kms_key_arn]
  }

  statement {
    sid       = "EscribirLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${local.log_group_arn["control_plazos"]}:*"]
  }
}

resource "aws_iam_role_policy" "control_plazos" {
  name   = "permisos-minimos"
  role   = aws_iam_role.this["control_plazos"].id
  policy = data.aws_iam_policy_document.control_plazos.json
}

data "aws_iam_policy_document" "procesamiento" {
  statement {
    sid       = "ConsumirLaCola"
    actions   = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:ChangeMessageVisibility", "sqs:GetQueueAttributes"]
    resources = [var.queue_arn]
  }

  statement {
    sid     = "GuardarReclamosEHistorial"
    actions = ["dynamodb:PutItem", "dynamodb:UpdateItem", "dynamodb:GetItem", "dynamodb:ConditionCheckItem"]
    resources = [
      var.table_arn,
      "${var.table_arn}/index/*",
    ]
  }

  statement {
    sid       = "CifrarYDescifrar"
    actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
    resources = [var.kms_key_arn]
  }

  statement {
    sid       = "EscribirLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${local.log_group_arn["procesamiento"]}:*"]
  }
}

resource "aws_iam_role_policy" "procesamiento" {
  name   = "permisos-minimos"
  role   = aws_iam_role.this["procesamiento"].id
  policy = data.aws_iam_policy_document.procesamiento.json
}

data "aws_iam_policy_document" "notificaciones" {
  statement {
    sid       = "EnviarCorreos"
    actions   = ["ses:SendEmail", "ses:SendRawEmail", "ses:SendTemplatedEmail"]
    resources = [var.ses_identity_arn, var.ses_configuration_set_arn]
  }

  statement {
    sid       = "DescifrarPlantillas"
    actions   = ["kms:Decrypt"]
    resources = [var.kms_key_arn]
  }

  statement {
    sid       = "EscribirLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${local.log_group_arn["notificaciones"]}:*"]
  }
}

resource "aws_iam_role_policy" "notificaciones" {
  name   = "permisos-minimos"
  role   = aws_iam_role.this["notificaciones"].id
  policy = data.aws_iam_policy_document.notificaciones.json
}

resource "aws_cloudwatch_log_group" "this" {
  for_each = local.functions

  name              = "/aws/lambda/${var.name_prefix}-${each.value.suffix}"
  retention_in_days = var.log_retention_days
  kms_key_id        = var.kms_key_arn

  tags = {
    Name = "logs-${each.value.suffix}"
  }
}

resource "aws_lambda_function" "this" {
  for_each = local.functions

  function_name = "${var.name_prefix}-${each.value.suffix}"
  description   = each.value.description
  role          = aws_iam_role.this[each.key].arn
  runtime       = var.runtime
  handler       = each.value.handler
  memory_size   = each.value.memory
  timeout       = each.value.timeout
  kms_key_arn   = var.kms_key_arn

  filename         = data.archive_file.this[each.key].output_path
  source_code_hash = data.archive_file.this[each.key].output_base64sha256

  environment {
    variables = merge(local.common_env, each.value.env)
  }

  tracing_config {
    mode = "Active"
  }

  vpc_config {
    subnet_ids         = var.subnet_ids
    security_group_ids = [var.security_group_id]
  }

  depends_on = [
    aws_iam_role_policy.reclamos,
    aws_iam_role_policy.reportes,
    aws_iam_role_policy.control_plazos,
    aws_iam_role_policy.procesamiento,
    aws_iam_role_policy.notificaciones,
    aws_iam_role_policy_attachment.vpc_access,
    aws_iam_role_policy_attachment.xray,
    aws_cloudwatch_log_group.this,
  ]
}

resource "aws_lambda_event_source_mapping" "procesamiento" {
  event_source_arn                   = var.queue_arn
  function_name                      = aws_lambda_function.this["procesamiento"].arn
  batch_size                         = 10
  maximum_batching_window_in_seconds = 5
  function_response_types            = ["ReportBatchItemFailures"]
  enabled                            = true
}
