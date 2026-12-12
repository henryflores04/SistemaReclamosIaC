resource "aws_sqs_queue" "dlq" {
  name                      = "${var.name_prefix}-cola-reclamos-dlq"
  message_retention_seconds = 1209600
  kms_master_key_id         = var.kms_key_arn

  tags = {
    Name = "cola-reclamos-dlq"
  }
}

resource "aws_sqs_queue" "reclamos" {
  name                       = "${var.name_prefix}-cola-reclamos"
  visibility_timeout_seconds = 60
  message_retention_seconds  = 345600
  receive_wait_time_seconds  = 20
  kms_master_key_id          = var.kms_key_arn

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = 3
  })

  tags = {
    Name = "cola-reclamos"
  }
}

resource "aws_sns_topic" "notificaciones" {
  name              = "${var.name_prefix}-tema-notificaciones"
  kms_master_key_id = var.kms_key_arn

  tags = {
    Name = "tema-notificaciones"
  }
}

resource "aws_sesv2_configuration_set" "this" {
  configuration_set_name = "${var.name_prefix}-correos"

  reputation_options {
    reputation_metrics_enabled = true
  }

  sending_options {
    sending_enabled = true
  }

  tags = {
    Name = "configuracion-correos"
  }

  lifecycle {
    ignore_changes = [delivery_options]
  }
}

resource "aws_sesv2_email_identity" "this" {
  email_identity         = var.ses_sender_identity
  configuration_set_name = aws_sesv2_configuration_set.this.configuration_set_name

  tags = {
    Name = "identidad-ses"
  }
}
