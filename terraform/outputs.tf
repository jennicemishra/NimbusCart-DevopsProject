output "web_public_ip" {
  description = "Public IP of the Web Tier EC2 instance"
  value       = aws_instance.web_tier.public_ip
}

output "app_private_ip" {
  description = "Private IP of the App Tier EC2 instance"
  value       = aws_instance.app_tier.private_ip
}

output "db_endpoint" {
  description = "RDS database endpoint"
  value       = aws_db_instance.nimbuscart.endpoint
}

output "peering_connection_id" {
  description = "ID of the VPC Peering Connection"
  value       = aws_vpc_peering_connection.app_to_data.id
}

output "nat_gateway_public_ip" {
  description = "Public IP of the NAT Gateway"
  value       = aws_eip.nat.public_ip
}

output "frontend_url" {
  description = "URL to access the frontend"
  value       = "http://${aws_instance.web_tier.public_ip}"
}
