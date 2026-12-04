data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

locals {
  name_prefix = "${var.project_name}-${var.environment}"

  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition

  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      Course      = "Infraestructura como Código"
      ManagedBy   = "Terraform"
    },
    var.tags,
  )

  lambda_source_dir   = "${path.root}/src/functions"
  frontend_source_dir = "${path.root}/src/frontend"
}
