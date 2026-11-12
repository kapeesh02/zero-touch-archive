# Input variables: the settings you can change without touching main.tf.
# Override one with:  terraform apply -var="backup_interval_minutes=5"

variable "db_password" {
  description = "Password for both PostgreSQL containers (demo only)"
  type        = string
  default     = "demo-password"
}

variable "backup_interval_minutes" {
  description = "How often the dashboard starts a backup"
  type        = number
  default     = 10
}
