output "api_url" {
  description = "URL pública de la API (se usa en el frontend)."
  value       = module.api.invoke_url
}

output "frontend_url" {
  description = "URL del sitio web publicado en CloudFront."
  value       = "https://${module.edge.distribution_domain_name}"
}

output "frontend_bucket" {
  description = "Bucket S3 donde se publica el frontend."
  value       = module.edge.bucket_name
}

output "cognito_user_pool_id" {
  description = "User Pool de Cognito que autentica a ciudadanos y gestores."
  value       = module.auth.user_pool_id
}

output "cognito_client_id" {
  description = "Client id que usa el frontend para iniciar sesión."
  value       = module.auth.client_id
}

output "cola_reclamos_url" {
  description = "URL de la cola SQS cola-reclamos."
  value       = module.messaging.queue_url
}

output "tabla_reclamos" {
  description = "Nombre de la tabla DynamoDB tabla-reclamos."
  value       = module.data.table_name
}

output "kms_alias" {
  description = "Alias de la llave KMS que cifra los datos del sistema."
  value       = module.security.kms_alias_name
}

output "cloudtrail_bucket" {
  description = "Bucket donde CloudTrail guarda los registros de auditoría."
  value       = module.security.cloudtrail_bucket_name
}

output "alarmas" {
  description = "Alarmas de CloudWatch creadas para RNF-10."
  value       = module.observability.alarm_names
}

output "dashboard_url" {
  description = "Tablero de CloudWatch con las métricas del sistema."
  value       = module.observability.dashboard_url
}

output "backup_vault" {
  description = "Bóveda primaria de AWS Backup."
  value       = module.backup.vault_name
}
