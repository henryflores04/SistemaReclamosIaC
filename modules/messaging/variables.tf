variable "name_prefix" {
  description = "Prefijo de los nombres de los recursos."
  type        = string
}

variable "kms_key_arn" {
  description = "ARN de la llave KMS con la que se cifran cola, tema y bucket."
  type        = string
}

variable "ses_sender_identity" {
  description = "Correo o dominio verificado en SES."
  type        = string
}
