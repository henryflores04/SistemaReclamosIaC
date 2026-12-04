data "aws_region" "current" {}

locals {
  vpce_services = {
    sqs = "com.amazonaws.${data.aws_region.current.name}.sqs"
    sns = "com.amazonaws.${data.aws_region.current.name}.sns"
    ses = "com.amazonaws.${data.aws_region.current.name}.email"
  }

  subnet_names = ["a", "b"]
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "vpc-reclamos"
  }
}

resource "aws_subnet" "private" {
  count = length(var.private_subnet_cidrs)

  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.private_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = false

  tags = {
    Name = "subred-privada-${local.subnet_names[count.index]}"
  }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "rtb-privada"
  }
}

resource "aws_route_table_association" "private" {
  count = length(aws_subnet.private)

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

resource "aws_security_group" "lambda" {
  name        = "${var.name_prefix}-sg-lambda"
  description = "Salida de las Lambdas unicamente hacia sg-vpce por TCP 443 (RNF-05)."
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "sg-lambda"
  }
}

resource "aws_security_group" "vpce" {
  name        = "${var.name_prefix}-sg-vpce"
  description = "Acepta conexiones solo desde sg-lambda y responde dentro de la VPC (RNF-05)."
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "sg-vpce"
  }
}

resource "aws_security_group_rule" "lambda_to_vpce_https" {
  type        = "egress"
  description = "HTTPS hacia los VPC endpoints"
  from_port   = 443
  to_port     = 443
  protocol    = "tcp"

  security_group_id        = aws_security_group.lambda.id
  source_security_group_id = aws_security_group.vpce.id
}

resource "aws_security_group_rule" "lambda_to_dynamodb" {
  type        = "egress"
  description = "HTTPS hacia el Gateway Endpoint de DynamoDB"
  from_port   = 443
  to_port     = 443
  protocol    = "tcp"

  security_group_id = aws_security_group.lambda.id
  prefix_list_ids   = [aws_vpc_endpoint.dynamodb.prefix_list_id]
}

resource "aws_security_group_rule" "lambda_dns" {
  type        = "egress"
  description = "Consulta DNS al resolver de la VPC"
  from_port   = 53
  to_port     = 53
  protocol    = "udp"

  security_group_id = aws_security_group.lambda.id
  cidr_blocks       = [var.vpc_cidr]
}

resource "aws_security_group_rule" "vpce_from_lambda" {
  type        = "ingress"
  description = "HTTPS desde sg-lambda"
  from_port   = 443
  to_port     = 443
  protocol    = "tcp"

  security_group_id        = aws_security_group.vpce.id
  source_security_group_id = aws_security_group.lambda.id
}

resource "aws_security_group_rule" "vpce_egress_vpc" {
  type        = "egress"
  description = "Respuestas dentro de la VPC"
  from_port   = 0
  to_port     = 0
  protocol    = "-1"

  security_group_id = aws_security_group.vpce.id
  cidr_blocks       = [var.vpc_cidr]
}

resource "aws_vpc_endpoint" "dynamodb" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.name}.dynamodb"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]

  tags = {
    Name = "vpce-dynamodb"
  }
}

resource "aws_vpc_endpoint" "interface" {
  for_each = local.vpce_services

  vpc_id              = aws_vpc.this.id
  service_name        = each.value
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpce.id]
  private_dns_enabled = true

  tags = {
    Name = "vpce-${each.key}"
  }
}
