variable "name_prefix" {
  description = "Prefijo de los nombres de los recursos."
  type        = string
}

variable "vpc_cidr" {
  description = "Bloque CIDR de la VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Zonas de disponibilidad de la subred A y de la subred B."
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "CIDR de la subred privada A y de la subred privada B."
  type        = list(string)
}
