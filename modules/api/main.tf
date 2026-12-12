locals {
  path_ids = {
    reclamos        = aws_api_gateway_resource.reclamos.id
    reportes        = aws_api_gateway_resource.reportes.id
    plazos          = aws_api_gateway_resource.plazos.id
    revision_plazos = aws_api_gateway_resource.revision_plazos.id
  }

  path_keys = ["reclamos", "reportes", "plazos", "revision_plazos"]

  routes = {
    "POST /reclamos" = {
      path   = "reclamos"
      method = "POST"
      lambda = var.reclamos_invoke_arn
      auth   = true
    }
    "GET /reclamos" = {
      path   = "reclamos"
      method = "GET"
      lambda = var.reportes_invoke_arn
      auth   = true
    }
    "GET /reportes" = {
      path   = "reportes"
      method = "GET"
      lambda = var.reportes_invoke_arn
      auth   = true
    }
    "GET /plazos" = {
      path   = "plazos"
      method = "GET"
      lambda = var.control_plazos_invoke_arn
      auth   = true
    }
    "POST /plazos/revision" = {
      path   = "revision_plazos"
      method = "POST"
      lambda = var.control_plazos_invoke_arn
      auth   = true
    }
  }

  lambdas = {
    reclamos = {
      name = var.reclamos_function_name
    }
    reportes = {
      name = var.reportes_function_name
    }
    control_plazos = {
      name = var.control_plazos_function_name
    }
  }
}

resource "aws_api_gateway_rest_api" "this" {
  name        = "${var.name_prefix}-api-reclamos"
  description = "API del Sistema de Reclamos por Mensajería"

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  tags = {
    Name = "api-reclamos"
  }
}

resource "aws_api_gateway_authorizer" "cognito" {
  name            = "cognito"
  rest_api_id     = aws_api_gateway_rest_api.this.id
  type            = "COGNITO_USER_POOLS"
  provider_arns   = [var.user_pool_arn]
  identity_source = "method.request.header.Authorization"
}

resource "aws_api_gateway_resource" "reclamos" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_rest_api.this.root_resource_id
  path_part   = "reclamos"
}

resource "aws_api_gateway_resource" "reportes" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_rest_api.this.root_resource_id
  path_part   = "reportes"
}

resource "aws_api_gateway_resource" "plazos" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_rest_api.this.root_resource_id
  path_part   = "plazos"
}

resource "aws_api_gateway_resource" "revision_plazos" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.plazos.id
  path_part   = "revision"
}

resource "aws_api_gateway_method" "route" {
  for_each = local.routes

  rest_api_id   = aws_api_gateway_rest_api.this.id
  resource_id   = local.path_ids[each.value.path]
  http_method   = each.value.method
  authorization = each.value.auth ? "COGNITO_USER_POOLS" : "NONE"
  authorizer_id = each.value.auth ? aws_api_gateway_authorizer.cognito.id : null

  request_parameters = each.value.auth ? { "method.request.header.Authorization" = true } : null
}

resource "aws_api_gateway_integration" "route" {
  for_each = local.routes

  rest_api_id             = aws_api_gateway_rest_api.this.id
  resource_id             = local.path_ids[each.value.path]
  http_method             = aws_api_gateway_method.route[each.key].http_method
  type                    = "AWS_PROXY"
  integration_http_method = "POST"
  uri                     = each.value.lambda
}

resource "aws_lambda_permission" "this" {
  for_each = local.lambdas

  statement_id  = "AllowInvokeFromApiGateway"
  action        = "lambda:InvokeFunction"
  function_name = each.value.name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.this.execution_arn}/*/*"
}

resource "aws_api_gateway_method" "cors" {
  for_each = toset(local.path_keys)

  rest_api_id   = aws_api_gateway_rest_api.this.id
  resource_id   = local.path_ids[each.key]
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "cors" {
  for_each = toset(local.path_keys)

  rest_api_id       = aws_api_gateway_rest_api.this.id
  resource_id       = local.path_ids[each.key]
  http_method       = aws_api_gateway_method.cors[each.key].http_method
  type              = "MOCK"
  request_templates = { "application/json" = "{\"statusCode\": 200}" }
}

resource "aws_api_gateway_method_response" "cors" {
  for_each = toset(local.path_keys)

  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = local.path_ids[each.key]
  http_method = aws_api_gateway_method.cors[each.key].http_method
  status_code = "200"

  response_models = { "application/json" = "Empty" }

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Allow-Origin"  = true
  }
}

resource "aws_api_gateway_integration_response" "cors" {
  for_each = toset(local.path_keys)

  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = local.path_ids[each.key]
  http_method = aws_api_gateway_method.cors[each.key].http_method
  status_code = aws_api_gateway_method_response.cors[each.key].status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Content-Type,Authorization'"
    "method.response.header.Access-Control-Allow-Methods" = "'OPTIONS,GET,POST'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }

  depends_on = [aws_api_gateway_integration.cors]
}

resource "aws_cloudwatch_log_group" "api" {
  name              = "/aws/apigateway/${var.name_prefix}-api-reclamos"
  retention_in_days = var.log_retention_days
  kms_key_id        = var.kms_key_arn

  tags = {
    Name = "logs-api-reclamos"
  }
}

resource "aws_api_gateway_deployment" "this" {
  rest_api_id = aws_api_gateway_rest_api.this.id

  triggers = {
    redeployment = sha1(jsonencode([
      for key, route in local.routes : "${key}:${route.lambda}:${route.auth}"
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_api_gateway_integration.route,
    aws_api_gateway_integration_response.cors,
  ]
}

data "aws_partition" "current" {}

data "aws_iam_policy_document" "apigw_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["apigateway.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "apigw_logs" {
  name               = "${var.name_prefix}-apigw-logs-role"
  assume_role_policy = data.aws_iam_policy_document.apigw_assume.json

  tags = {
    Name = "apigw-logs-role"
  }
}

resource "aws_iam_role_policy_attachment" "apigw_logs" {
  role       = aws_iam_role.apigw_logs.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AmazonAPIGatewayPushToCloudWatchLogs"
}

resource "aws_api_gateway_account" "this" {
  cloudwatch_role_arn = aws_iam_role.apigw_logs.arn

  depends_on = [aws_iam_role_policy_attachment.apigw_logs]
}

resource "aws_api_gateway_stage" "this" {
  rest_api_id   = aws_api_gateway_rest_api.this.id
  deployment_id = aws_api_gateway_deployment.this.id
  stage_name    = var.stage_name
  description   = "Stage público de la API de reclamos"

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api.arn
    format = jsonencode({
      requestId          = "$context.requestId"
      ip                 = "$context.identity.sourceIp"
      requestTime        = "$context.requestTime"
      httpMethod         = "$context.httpMethod"
      resourcePath       = "$context.resourcePath"
      status             = "$context.status"
      protocol           = "$context.protocol"
      responseLength     = "$context.responseLength"
      integrationLatency = "$context.integrationLatency"
      responseLatency    = "$context.responseLatency"
      userAgent          = "$context.identity.userAgent"
      errorMessage       = "$context.error.message"
    })
  }

  tags = {
    Name = "api-reclamos-${var.stage_name}"
  }

  depends_on = [aws_api_gateway_account.this]
}

resource "aws_api_gateway_method_settings" "all" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  stage_name  = aws_api_gateway_stage.this.stage_name
  method_path = "*/*"

  settings {
    metrics_enabled        = true
    throttling_rate_limit  = var.throttling_rate_limit
    throttling_burst_limit = var.throttling_burst_limit
  }
}

resource "aws_wafv2_web_acl_association" "api" {
  resource_arn = aws_api_gateway_stage.this.arn
  web_acl_arn  = var.waf_web_acl_arn
}
