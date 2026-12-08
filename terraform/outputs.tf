
output "public_ip" {
  description = "Public IP address of EC2"
  value       = aws_instance.server.public_ip
}

output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.server.id
}

output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}

output "subnet_id" {
  description = "Public subnet ID"
  value       = aws_subnet.public.id
}

output "security_group_id" {
  description = "Security group ID"
  value       = aws_security_group.ec2.id
}
