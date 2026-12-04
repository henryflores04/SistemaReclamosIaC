output "regional_acl_arn" {
  description = "Web ACL regional que se asocia al stage de la API."
  value       = aws_wafv2_web_acl.regional.arn
}

output "cloudfront_acl_arn" {
  description = "Web ACL de alcance CLOUDFRONT que usa la distribución."
  value       = aws_wafv2_web_acl.cloudfront.arn
}

output "regional_acl_id" {
  description = "Id del Web ACL regional."
  value       = aws_wafv2_web_acl.regional.id
}

output "cloudfront_acl_id" {
  description = "Id del Web ACL de CloudFront."
  value       = aws_wafv2_web_acl.cloudfront.id
}
