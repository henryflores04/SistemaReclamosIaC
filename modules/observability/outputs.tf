output "alarm_names" {
  description = "Nombres de todas las alarmas creadas."
  value = concat(
    [
      aws_cloudwatch_metric_alarm.api_5xx_rate.alarm_name,
      aws_cloudwatch_metric_alarm.api_latency_p95.alarm_name,
      aws_cloudwatch_metric_alarm.dlq_messages.alarm_name,
      aws_cloudwatch_metric_alarm.queue_age.alarm_name,
    ],
    [for a in aws_cloudwatch_metric_alarm.lambda_errors : a.alarm_name],
  )
}

output "dashboard_name" {
  description = "Nombre del tablero de CloudWatch."
  value       = aws_cloudwatch_dashboard.this.dashboard_name
}

output "dashboard_url" {
  description = "Enlace al tablero en la consola de CloudWatch."
  value = join("", [
    "https://${data.aws_region.current.name}.console.aws.amazon.com/cloudwatch/home?region=",
    "${data.aws_region.current.name}#dashboards:name=${aws_cloudwatch_dashboard.this.dashboard_name}",
  ])
}
