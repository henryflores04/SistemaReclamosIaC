variable "name_prefix" {
  description = "Prefijo de los nombres de los recursos."
  type        = string
}

variable "runtime" {
  description = "Runtime de las funciones."
  type        = string
  default     = "python3.12"
}

variable "source_dir" {
  description = "Directorio con el código de cada función (una carpeta por función)."
  type        = string
}

variable "subnet_ids" {
  description = "Subredes privadas donde se ejecutan las Lambdas."
  type        = list(string)
}

variable "security_group_id" {
  description = "Security group sg-lambda."
  type        = string
}

variable "kms_key_arn" {
  description = "Llave KMS que cifra los datos que usan las funciones."
  type        = string
}

variable "queue_arn" {
  description = "ARN de la cola cola-reclamos."
  type        = string
}

variable "queue_url" {
  description = "URL de la cola cola-reclamos."
  type        = string
}

variable "table_name" {
  description = "Nombre de la tabla tabla-reclamos."
  type        = string
}

variable "table_arn" {
  description = "ARN de la tabla tabla-reclamos."
  type        = string
}

variable "topic_arn" {
  description = "ARN del tema tema-notificaciones."
  type        = string
}

variable "ses_from_address" {
  description = "Correo remitente verificado en SES."
  type        = string
}

variable "ses_configuration_set_name" {
  description = "Configuration set de SES."
  type        = string
}

variable "ses_identity_arn" {
  description = "ARN de la identidad de SES."
  type        = string
}

variable "ses_configuration_set_arn" {
  description = "ARN del configuration set de SES."
  type        = string
}

variable "log_retention_days" {
  description = "Días de retención de los logs."
  type        = number
  default     = 30
}
