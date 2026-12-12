output "queue_arn" {
  description = "ARN de la cola cola-reclamos."
  value       = aws_sqs_queue.reclamos.arn
}

output "queue_url" {
  description = "URL de la cola cola-reclamos."
  value       = aws_sqs_queue.reclamos.url
}

output "queue_name" {
  description = "Nombre de la cola cola-reclamos."
  value       = aws_sqs_queue.reclamos.name
}

output "dlq_arn" {
  description = "ARN de la cola de mensajes fallidos."
  value       = aws_sqs_queue.dlq.arn
}

output "dlq_url" {
  description = "URL de la cola de mensajes fallidos."
  value       = aws_sqs_queue.dlq.url
}

output "dlq_name" {
  description = "Nombre de la cola de mensajes fallidos."
  value       = aws_sqs_queue.dlq.name
}

output "topic_arn" {
  description = "ARN del tema tema-notificaciones."
  value       = aws_sns_topic.notificaciones.arn
}

output "topic_name" {
  description = "Nombre del tema tema-notificaciones."
  value       = aws_sns_topic.notificaciones.name
}

output "ses_identity_arn" {
  description = "ARN de la identidad de SES que firma los correos."
  value       = aws_sesv2_email_identity.this.arn
}

output "ses_sender_identity" {
  description = "Correo o dominio que firma los correos."
  value       = aws_sesv2_email_identity.this.email_identity
}

output "ses_configuration_set_name" {
  description = "Configuration set de SES con métricas de reputación."
  value       = aws_sesv2_configuration_set.this.configuration_set_name
}

output "ses_configuration_set_arn" {
  description = "ARN del configuration set de SES."
  value       = aws_sesv2_configuration_set.this.arn
}
