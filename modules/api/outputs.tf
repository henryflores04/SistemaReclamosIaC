output "rest_api_id" {
  description = "Id de la API."
  value       = aws_api_gateway_rest_api.this.id
}

output "rest_api_name" {
  description = "Nombre de la API, usado como dimensión de las métricas."
  value       = aws_api_gateway_rest_api.this.name
}

output "stage_name" {
  description = "Stage publicado."
  value       = aws_api_gateway_stage.this.stage_name
}

output "invoke_url" {
  description = "URL base de la API publicada."
  value       = aws_api_gateway_stage.this.invoke_url
}

output "execution_arn" {
  description = "ARN de ejecución de la API."
  value       = aws_api_gateway_rest_api.this.execution_arn
}

output "stage_arn" {
  description = "ARN del stage (el que se asocia al WAF)."
  value       = aws_api_gateway_stage.this.arn
}
