variable "name_prefix" {
  description = "Prefijo de los nombres de los recursos."
  type        = string
}

variable "kms_key_arn" {
  description = "Llave KMS con la que se cifra el bucket del sitio."
  type        = string
}

variable "waf_web_acl_arn" {
  description = "ARN del Web ACL de alcance CLOUDFRONT."
  type        = string
}

variable "frontend_source_dir" {
  description = "Carpeta con el sitio estático que se publica."
  type        = string
}

variable "price_class" {
  description = "Clase de precio de CloudFront."
  type        = string
  default     = "PriceClass_100"
}
