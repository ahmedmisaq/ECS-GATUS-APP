output "db_address" {
  description = "Database hostname"
  value       = aws_db_instance.fider_db.address
}

output "db_port" {
  description = "Database port"
  value       = aws_db_instance.fider_db.port
}

output "db_name" {
  description = "Database name"
  value       = aws_db_instance.fider_db.db_name
}

output "db_secret_arn" {
  description = "Master secret ARN"
  value       = aws_db_instance.fider_db.master_user_secret[0].secret_arn
}

output "rds_sg_id" {
  description = "RDS security group ID"
  value       = aws_security_group.db_fider__sg.id
}
