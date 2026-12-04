variable "name_prefix" {
  description = "Prefijo de los nombres de los recursos."
  type        = string
}

variable "rate_limit" {
  description = "Peticiones permitidas por IP cada 5 minutos (RNF-04)."
  type        = number
  default     = 300
}
