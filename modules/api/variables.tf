variable "name_prefix" {
  description = "Prefijo de los nombres de los recursos."
  type        = string
}

variable "stage_name" {
  description = "Nombre del stage publicado."
  type        = string
  default     = "prod"
}

variable "throttling_rate_limit" {
  description = "Peticiones por segundo antes de responder 429 (RNF-09)."
  type        = number
  default     = 2000
}

variable "throttling_burst_limit" {
  description = "Ráfaga máxima de peticiones."
  type        = number
  default     = 4000
}

variable "user_pool_arn" {
  description = "ARN del User Pool de Cognito."
  type        = string
}

variable "reclamos_invoke_arn" {
  description = "invoke ARN de Lambda Reclamos."
  type        = string
}

variable "reportes_invoke_arn" {
  description = "invoke ARN de Lambda Reportes."
  type        = string
}

variable "control_plazos_invoke_arn" {
  description = "invoke ARN de Lambda ControlPlazos."
  type        = string
}

variable "reclamos_function_name" {
  description = "Nombre de Lambda Reclamos (para el permiso de invocación)."
  type        = string
}

variable "reportes_function_name" {
  description = "Nombre de Lambda Reportes."
  type        = string
}

variable "control_plazos_function_name" {
  description = "Nombre de Lambda ControlPlazos."
  type        = string
}

variable "waf_web_acl_arn" {
  description = "ARN del Web ACL regional que protege la API."
  type        = string
}

variable "log_retention_days" {
  description = "Días de retención del log de acceso."
  type        = number
  default     = 30
}

variable "kms_key_arn" {
  description = "Llave KMS del log de acceso."
  type        = string
}
