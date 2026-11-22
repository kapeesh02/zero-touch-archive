# Values Terraform prints after "terraform apply".

output "dashboard_url" {
  description = "Where to open the dashboard"
  value       = "http://localhost:8080"
}

output "nagios_url" {
  description = "Where to open Nagios"
  value       = "http://localhost:8081 (login: nagiosadmin / nagios)"
}
