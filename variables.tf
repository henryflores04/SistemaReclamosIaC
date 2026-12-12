variable "project_name" {
  description = "Nombre del proyecto. Se usa como prefijo de todos los recursos."
  type        = string
  default     = "sistema-reclamos"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,30}$", var.project_name))
    error_message = "project_name debe tener entre 3 y 30 caracteres: minÃºsculas, nÃºmeros y guiones."
  }
}

variable "environment" {
  description = "Ambiente del despliegue (dev, prod...). Se usa como sufijo de los nombres."
  type        = string
  default     = "dev"
}

variable "region" {
  description = "RegiÃ³n principal del sistema (ver Figura 1)."
  type        = string
  default     = "us-east-1"
}

variable "dr_region" {
  description = "RegiÃ³n de respaldo para AWS Backup (RNF-11). Debe ser distinta de region."
  type        = string
  default     = "us-west-2"

  validation {
    condition     = var.dr_region != var.region
    error_message = "dr_region debe ser distinta de region: AWS Backup copia a otra regiÃ³n."
  }
}

variable "availability_zones" {
  description = "Zonas de disponibilidad de las subredes A y B (AZ-01 y AZ-02)."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]

  validation {
    condition     = length(var.availability_zones) == 2
    error_message = "Se requieren exactamente dos zonas de disponibilidad (AZ-01 y AZ-02)."
  }
}

variable "vpc_cidr" {
  description = "Bloque CIDR de la VPC vpc-reclamos."
  type        = string
  default     = "10.0.0.0/16"
}

variable "private_subnet_cidrs" {
  description = "CIDR de la subred privada A (AZ-01) y de la subred privada B (AZ-02)."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]

  validation {
    condition     = length(var.private_subnet_cidrs) == 2
    error_message = "Se requieren dos subredes privadas (A y B)."
  }
}

variable "lambda_runtime" {
  description = "Runtime de las cinco funciones Lambda."
  type        = string
  default     = "python3.12"
}

variable "log_retention_days" {
  description = "DÃ­as de retenciÃ³n de los logs en CloudWatch (RNF-06, RNF-10)."
  type        = number
  default     = 30
}

variable "api_stage_name" {
  description = "Nombre del stage publicado de la API."
  type        = string
  default     = "prod"
}

variable "api_throttling_rate_limit" {
  description = "Peticiones por segundo que admite la API antes de responder 429 (RNF-09)."
  type        = number
  default     = 2000
}

variable "api_throttling_burst_limit" {
  description = "RÃ¡faga mÃ¡xima de peticiones de la API."
  type        = number
  default     = 4000
}

variable "waf_rate_limit" {
  description = "Peticiones permitidas por IP cada 5 minutos."
  type        = number
  default     = 300
}

variable "ses_sender_identity" {
  description = "Correo o dominio verificado en SES que firma los avisos del sistema."
  type        = string
  default     = "no-reply@example.com"
}

variable "support_email" {
  description = "Correo del equipo de soporte (regla R4). Si queda vacÃ­o no se suscribe a SNS."
  type        = string
  default     = ""
}

variable "cloudtrail_retention_days" {
  description = "DÃ­as que se conservan los registros de CloudTrail en S3 (RNF-06)."
  type        = number
  default     = 90
}

variable "backup_retention_days" {
  description = "DÃ­as que se conservan los respaldos de tabla-reclamos (RNF-11)."
  type        = number
  default     = 35
}

variable "budget_limit_usd" {
  description = "Presupuesto mensual en USD que vigila la alerta de costos."
  type        = number
  default     = 10
}

variable "budget_email" {
  description = "Correo que recibe la alerta de presupuesto. VacÃ­o = sin notificaciÃ³n."
  type        = string
  default     = ""
}

variable "cloudfront_price_class" {
  description = "Clase de precio de la distribuciÃ³n de CloudFront."
  type        = string
  default     = "PriceClass_100"
}

variable "tags" {
  description = "Etiquetas adicionales para todos los recursos."
  type        = map(string)
  default     = {}
}
