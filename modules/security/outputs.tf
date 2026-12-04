output "kms_data_key_arn" {
  description = "ARN de la llave KMS de datos."
  value       = aws_kms_key.data.arn
}

output "kms_data_key_id" {
  description = "Id de la llave KMS de datos."
  value       = aws_kms_key.data.key_id
}

output "kms_alias_name" {
  description = "Alias de la llave KMS de datos."
  value       = aws_kms_alias.data.name
}

output "cloudtrail_bucket_name" {
  description = "Bucket S3 donde CloudTrail guarda los registros."
  value       = aws_s3_bucket.cloudtrail.id
}

output "cloudtrail_arn" {
  description = "ARN del trail."
  value       = aws_cloudtrail.this.arn
}
