output "db_endpoint" {
  value = aws_db_instance.main.endpoint
}

output "db_address" {
  description = "Database hostname without the port"
  value       = aws_db_instance.main.address
}

output "db_name" {
  value = aws_db_instance.main.db_name
}

output "db_secret_arn" {
  description = "Secrets Manager secret holding the master username and password"
  value       = aws_db_instance.main.master_user_secret[0].secret_arn
}
