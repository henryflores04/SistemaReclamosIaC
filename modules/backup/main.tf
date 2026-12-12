data "aws_partition" "current" {}

resource "aws_backup_vault" "primary" {
  name        = "${var.name_prefix}-vault-reclamos"
  kms_key_arn = var.kms_key_arn

  tags = {
    Name = "vault-reclamos"
  }
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "kms_dr" {
  statement {
    sid    = "AdministracionDeLaCuenta"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"]
    }

    actions   = ["kms:*"]
    resources = ["*"]
  }

  statement {
    sid    = "AwsBackup"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }

    actions   = ["kms:Decrypt", "kms:GenerateDataKey", "kms:ReEncrypt*", "kms:DescribeKey", "kms:CreateGrant"]
    resources = ["*"]
  }
}

resource "aws_kms_key" "dr" {
  provider = aws.dr

  description             = "Llave de las copias de respaldo en la region de desastre"
  deletion_window_in_days = 30
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.kms_dr.json

  tags = {
    Name = "${var.name_prefix}-kms-dr"
  }
}

resource "aws_kms_alias" "dr" {
  provider = aws.dr

  name          = "alias/${var.name_prefix}-dr"
  target_key_id = aws_kms_key.dr.key_id
}

resource "aws_backup_vault" "dr" {
  provider = aws.dr

  name        = "${var.name_prefix}-vault-reclamos-dr"
  kms_key_arn = aws_kms_key.dr.arn

  tags = {
    Name = "vault-reclamos-dr"
  }
}

data "aws_iam_policy_document" "backup_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "backup" {
  name               = "${var.name_prefix}-backup-role"
  assume_role_policy = data.aws_iam_policy_document.backup_assume.json

  tags = {
    Name = "backup-role"
  }
}

resource "aws_iam_role_policy_attachment" "backup" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_iam_role_policy_attachment" "restore" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}

resource "aws_backup_plan" "this" {
  name = "${var.name_prefix}-plan-reclamos"

  rule {
    rule_name         = "respaldo-diario"
    target_vault_name = aws_backup_vault.primary.name
    schedule          = var.schedule
    start_window      = 60
    completion_window = 180

    lifecycle {
      delete_after = var.retention_days
    }

    copy_action {
      destination_vault_arn = aws_backup_vault.dr.arn

      lifecycle {
        delete_after = var.retention_days
      }
    }
  }

  tags = {
    Name = "plan-reclamos"
  }
}

resource "aws_backup_selection" "reclamos" {
  name         = "${var.name_prefix}-seleccion-reclamos"
  plan_id      = aws_backup_plan.this.id
  iam_role_arn = aws_iam_role.backup.arn

  resources = [var.table_arn]
}
