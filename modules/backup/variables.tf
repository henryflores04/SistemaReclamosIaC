variable "name_prefix" {
  description = "Prefijo de los nombres de los recursos."
  type        = string
}

variable "kms_key_arn" {
  description = "Llave KMS de la bóveda primaria."
  type        = string
}

variable "table_arn" {
  description = "ARN de la tabla tabla-reclamos que se respalda."
  type        = string
}

variable "schedule" {
  description = "Expresión cron del respaldo diario (hora UTC)."
  type        = string
  default     = "cron(0 5 ? * * *)"
}

variable "retention_days" {
  description = "Días que se conservan los respaldos (RNF-11)."
  type        = number
  default     = 35
}
