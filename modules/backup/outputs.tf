output "vault_name" {
  description = "Bóveda primaria de AWS Backup."
  value       = aws_backup_vault.primary.name
}

output "dr_vault_arn" {
  description = "ARN de la bóveda de la región de desastre."
  value       = aws_backup_vault.dr.arn
}

output "plan_id" {
  description = "Id del plan de respaldo."
  value       = aws_backup_plan.this.id
}

output "backup_role_arn" {
  description = "Rol que usa AWS Backup."
  value       = aws_iam_role.backup.arn
}
