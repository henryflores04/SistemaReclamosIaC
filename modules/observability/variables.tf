variable "name_prefix" {
  description = "Prefijo de los nombres de los recursos."
  type        = string
}

variable "api_name" {
  description = "Nombre de la API en API Gateway (dimensión ApiName)."
  type        = string
}

variable "api_stage_name" {
  description = "Stage publicado de la API (dimensión Stage)."
  type        = string
}

variable "lambda_function_names" {
  description = "Nombres de las cinco funciones Lambda."
  type        = list(string)
}

variable "queue_name" {
  description = "Nombre de la cola cola-reclamos."
  type        = string
}

variable "dlq_name" {
  description = "Nombre de la cola de mensajes fallidos."
  type        = string
}

variable "alarm_topic_arn" {
  description = "Tema SNS que recibe las alarmas."
  type        = string
}

variable "api_5xx_rate_threshold" {
  description = "Porcentaje de errores 5xx que activa la alarma (RNF-10)."
  type        = number
  default     = 1
}

variable "api_latency_threshold_ms" {
  description = "Latencia p95 en milisegundos que activa la alarma (RNF-08)."
  type        = number
  default     = 2000
}

variable "lambda_error_rate_threshold" {
  description = "Porcentaje de errores de Lambda que activa la alarma (RNF-10)."
  type        = number
  default     = 1
}

variable "backlog_seconds" {
  description = "Antigüedad del mensaje más viejo antes de alertar."
  type        = number
  default     = 300
}

variable "budget_limit_usd" {
  description = "Presupuesto mensual en USD que vigila la alerta de costos."
  type        = number
  default     = 10
}

variable "budget_email" {
  description = "Correo que recibe la alerta de presupuesto. Vacío = sin notificación."
  type        = string
  default     = ""
}
