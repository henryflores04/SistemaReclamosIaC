data "aws_region" "current" {}

locals {
  api_dimensions = {
    ApiName = var.api_name
    Stage   = var.api_stage_name
  }
}

resource "aws_cloudwatch_metric_alarm" "api_5xx_rate" {
  alarm_name          = "${var.name_prefix}-api-errores-5xx"
  alarm_description   = "RNF-10: más del ${var.api_5xx_rate_threshold} % de respuestas 5xx en API Gateway."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  threshold           = var.api_5xx_rate_threshold
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alarm_topic_arn]

  metric_query {
    id          = "errores"
    label       = "Errores 5xx"
    return_data = false

    metric {
      namespace   = "AWS/ApiGateway"
      metric_name = "5XXError"
      period      = 300
      stat        = "Sum"
      dimensions  = local.api_dimensions
    }
  }

  metric_query {
    id          = "peticiones"
    label       = "Peticiones"
    return_data = false

    metric {
      namespace   = "AWS/ApiGateway"
      metric_name = "Count"
      period      = 300
      stat        = "Sum"
      dimensions  = local.api_dimensions
    }
  }

  metric_query {
    id          = "tasa"
    label       = "Porcentaje de errores 5xx"
    expression  = "IF(peticiones > 0, 100 * errores / peticiones, 0)"
    return_data = true
  }
}

resource "aws_cloudwatch_metric_alarm" "api_latency_p95" {
  alarm_name          = "${var.name_prefix}-api-latencia-p95"
  alarm_description   = "RNF-08: el p95 de API Gateway supera ${var.api_latency_threshold_ms} ms."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  threshold           = var.api_latency_threshold_ms
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alarm_topic_arn]

  metric_query {
    id          = "latencia"
    label       = "Latencia p95"
    return_data = true

    metric {
      namespace   = "AWS/ApiGateway"
      metric_name = "Latency"
      period      = 300
      stat        = "p95"
      dimensions  = local.api_dimensions
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  for_each = toset(var.lambda_function_names)

  alarm_name          = "${var.name_prefix}-lambda-errores-${each.key}"
  alarm_description   = "RNF-10: más del ${var.lambda_error_rate_threshold} % de invocaciones fallidas."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  threshold           = var.lambda_error_rate_threshold
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alarm_topic_arn]

  metric_query {
    id          = "errores"
    label       = "Errores"
    return_data = false

    metric {
      namespace   = "AWS/Lambda"
      metric_name = "Errors"
      period      = 300
      stat        = "Sum"
      dimensions  = { FunctionName = each.key }
    }
  }

  metric_query {
    id          = "invocaciones"
    label       = "Invocaciones"
    return_data = false

    metric {
      namespace   = "AWS/Lambda"
      metric_name = "Invocations"
      period      = 300
      stat        = "Sum"
      dimensions  = { FunctionName = each.key }
    }
  }

  metric_query {
    id          = "tasa"
    label       = "Porcentaje de errores"
    expression  = "IF(invocaciones > 0, 100 * errores / invocaciones, 0)"
    return_data = true
  }
}

resource "aws_cloudwatch_metric_alarm" "dlq_messages" {
  alarm_name          = "${var.name_prefix}-cola-dlq-con-mensajes"
  alarm_description   = "RNF-10: hay mensajes en la DLQ que necesitan revisión manual."
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  dimensions          = { QueueName = var.dlq_name }
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alarm_topic_arn]
}

resource "aws_cloudwatch_metric_alarm" "queue_age" {
  alarm_name          = "${var.name_prefix}-cola-reclamos-atrasada"
  alarm_description   = "RNF-08: el mensaje más viejo de la cola supera ${var.backlog_seconds} s."
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateAgeOfOldestMessage"
  dimensions          = { QueueName = var.queue_name }
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 1
  threshold           = var.backlog_seconds
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alarm_topic_arn]
}

resource "aws_budgets_budget" "mensual" {
  name         = "${var.name_prefix}-presupuesto-mensual"
  budget_type  = "COST"
  limit_amount = format("%.2f", var.budget_limit_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  dynamic "notification" {
    for_each = var.budget_email == "" ? [] : [var.budget_email]

    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = 80
      threshold_type             = "PERCENTAGE"
      notification_type          = "ACTUAL"
      subscriber_email_addresses = [notification.value]
    }
  }
}

resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = "${var.name_prefix}-reclamos"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          title   = "API: latencia p95 y errores 5xx"
          region  = data.aws_region.current.name
          view    = "timeSeries"
          period  = 300
          metrics = [
            ["AWS/ApiGateway", "Latency", "ApiName", var.api_name, "Stage", var.api_stage_name, { stat = "p95", label = "Latencia p95 (ms)" }],
            ["AWS/ApiGateway", "5XXError", "ApiName", var.api_name, "Stage", var.api_stage_name, { stat = "Sum", label = "Errores 5xx" }],
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        properties = {
          title   = "Cola de reclamos"
          region  = data.aws_region.current.name
          view    = "timeSeries"
          period  = 300
          metrics = [
            ["AWS/SQS", "ApproximateNumberOfMessagesVisible", "QueueName", var.queue_name, { stat = "Maximum", label = "Mensajes en cola" }],
            ["AWS/SQS", "ApproximateNumberOfMessagesVisible", "QueueName", var.dlq_name, { stat = "Maximum", label = "Mensajes en DLQ" }],
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 24
        height = 6
        properties = {
          title  = "Errores por función Lambda"
          region = data.aws_region.current.name
          view   = "timeSeries"
          period = 300
          metrics = [
            for fn in var.lambda_function_names :
            ["AWS/Lambda", "Errors", "FunctionName", fn, { stat = "Sum" }]
          ]
        }
      },
    ]
  })
}
