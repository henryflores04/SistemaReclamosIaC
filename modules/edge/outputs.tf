output "bucket_name" {
  description = "Nombre del bucket del frontend."
  value       = aws_s3_bucket.frontend.id
}

output "bucket_arn" {
  description = "ARN del bucket del frontend."
  value       = aws_s3_bucket.frontend.arn
}

output "distribution_id" {
  description = "Id de la distribución de CloudFront."
  value       = aws_cloudfront_distribution.this.id
}

output "distribution_domain_name" {
  description = "Dominio de CloudFront del sitio."
  value       = aws_cloudfront_distribution.this.domain_name
}

output "distribution_arn" {
  description = "ARN de la distribución."
  value       = aws_cloudfront_distribution.this.arn
}
