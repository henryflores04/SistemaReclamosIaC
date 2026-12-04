output "table_name" {
  description = "Nombre de la tabla tabla-reclamos."
  value       = aws_dynamodb_table.reclamos.name
}

output "table_arn" {
  description = "ARN de la tabla tabla-reclamos."
  value       = aws_dynamodb_table.reclamos.arn
}
