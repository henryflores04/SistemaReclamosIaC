variable "name_prefix" {
  description = "Prefijo de los nombres de los recursos."
  type        = string
}

variable "kms_key_arn" {
  description = "ARN de la llave KMS con la que se cifra la tabla."
  type        = string
}
