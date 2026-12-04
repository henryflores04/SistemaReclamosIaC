output "user_pool_id" {
  description = "Id del User Pool de Cognito."
  value       = aws_cognito_user_pool.this.id
}

output "user_pool_arn" {
  description = "ARN del User Pool, usado por el authorizer de API Gateway."
  value       = aws_cognito_user_pool.this.arn
}

output "client_id" {
  description = "Client id que usa el frontend."
  value       = aws_cognito_user_pool_client.web.id
}

output "gestores_group_name" {
  description = "Nombre del grupo del personal de la entidad."
  value       = aws_cognito_user_group.gestores.name
}
