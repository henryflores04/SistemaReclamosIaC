variable "project_name" {
  description = "Nombre del proyecto; se usa para nombrar el bucket y la tabla."
  type        = string
  default     = "sistema-reclamos"
}

variable "region" {
  description = "Región donde viven el bucket de estado y la tabla de bloqueo."
  type        = string
  default     = "sa-east-1"
}
