variable "name_prefix" {
  description = "Prefijo de los nombres de los recursos."
  type        = string
}

variable "cloudtrail_retention_days" {
  description = "Días de conservación de los registros de CloudTrail (RNF-06)."
  type        = number
  default     = 90
}
