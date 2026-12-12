variable "project_id" {
  description = "ID del proyecto académico de GCP."
  type        = string
}

variable "region" {
  description = "Región principal de GCP."
  type        = string
  default     = "us-central1"
}

variable "environment" {
  description = "Nombre corto del entorno."
  type        = string
  default     = "demo"
}

variable "receiver_image" {
  description = "Imagen existente para el servicio Receiver."
  type        = string
}

variable "inference_image" {
  description = "Imagen existente para el servicio de inferencia."
  type        = string
}

variable "billing_account_id" {
  description = "Cuenta de facturación opcional para crear un presupuesto."
  type        = string
  default     = ""
}

variable "monthly_budget_usd" {
  description = "Presupuesto mensual académico."
  type        = number
  default     = 100
}
