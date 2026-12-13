output "vpc_id" {
  description = "MedPharm VPC ID"
  value       = aws_vpc.medpharm_vpc.id
}
output "public_subnet_id" {
  value = aws_subnet.public.id
}

output "private_subnet_id" {
  value = aws_subnet.private.id
}
output "ec2_instance_id" {
  description = "MedPharm EC2 Instance ID"
  value       = aws_instance.medpharm.id
}

output "ec2_elastic_ip" {
  description = "Static Elastic IP attached to MedPharm EC2"
  value       = aws_eip.medpharm_eip.public_ip
}
