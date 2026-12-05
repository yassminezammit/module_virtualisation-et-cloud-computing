output "vpc_id" {
 value = aws_vpc.vpc.id
}

output "vm_ips" {
 value = aws_instance.vm[*].public_ip
}

output "db_endpoint" {
 value = aws_db_instance.db.endpoint
}
