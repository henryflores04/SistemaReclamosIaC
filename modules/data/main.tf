resource "aws_dynamodb_table" "reclamos" {
  name         = "${var.name_prefix}-tabla-reclamos"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "codigo"

  attribute {
    name = "codigo"
    type = "S"
  }

  attribute {
    name = "estado"
    type = "S"
  }

  attribute {
    name = "fecha_vencimiento"
    type = "S"
  }

  global_secondary_index {
    name            = "estado-index"
    hash_key        = "estado"
    range_key       = "fecha_vencimiento"
    projection_type = "ALL"
  }

  global_secondary_index {
    name            = "vencimiento-index"
    hash_key        = "fecha_vencimiento"
    projection_type = "ALL"
  }

  point_in_time_recovery {
    enabled = true
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = var.kms_key_arn
  }

  deletion_protection_enabled = true

  tags = {
    Name = "tabla-reclamos"
  }
}
