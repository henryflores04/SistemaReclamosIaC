output "state_bucket" {
  description = "Bucket donde se guarda terraform.tfstate."
  value       = aws_s3_bucket.state.id
}

output "lock_table" {
  description = "Tabla DynamoDB de bloqueo del estado."
  value       = aws_dynamodb_table.locks.name
}

output "backend_snippet" {
  description = "Bloque que hay que copiar en backend.tf del módulo principal."
  value       = <<-EOT
    terraform {
      backend "s3" {
        bucket         = "${aws_s3_bucket.state.id}"
        key            = "sistema-reclamos/terraform.tfstate"
        region         = "${var.region}"
        encrypt        = true
        dynamodb_table = "${aws_dynamodb_table.locks.name}"
      }
    }
  EOT
}
