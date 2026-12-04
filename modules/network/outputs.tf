output "vpc_id" {
  description = "Id de la VPC vpc-reclamos."
  value       = aws_vpc.this.id
}

output "private_subnet_ids" {
  description = "Subredes privadas A y B, en el orden de availability_zones."
  value       = aws_subnet.private[*].id
}

output "lambda_security_group_id" {
  description = "Security group de las Lambdas (sg-lambda)."
  value       = aws_security_group.lambda.id
}

output "vpce_security_group_id" {
  description = "Security group de los VPC endpoints (sg-vpce)."
  value       = aws_security_group.vpce.id
}

output "dynamodb_prefix_list_id" {
  description = "Prefix list del Gateway Endpoint de DynamoDB."
  value       = aws_vpc_endpoint.dynamodb.prefix_list_id
}
