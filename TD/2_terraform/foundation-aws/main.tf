# VPC
resource "aws_vpc" "vpc" {
 cidr_block = "10.0.0.0/16"
 tags       = { Name = "td-vpc" }
}

# Sous-réseaux (2 zones : obligatoire pour la base RDS)
resource "aws_subnet" "subnet_a" {
 vpc_id                  = aws_vpc.vpc.id
 cidr_block              = "10.0.1.0/24"
 availability_zone       = "eu-west-3a"
 map_public_ip_on_launch = true
}

resource "aws_subnet" "subnet_b" {
 vpc_id                  = aws_vpc.vpc.id
 cidr_block              = "10.0.2.0/24"
 availability_zone       = "eu-west-3b"
 map_public_ip_on_launch = true
}

# Accès Internet pour les VM
resource "aws_internet_gateway" "igw" {
 vpc_id = aws_vpc.vpc.id
}

resource "aws_route_table" "rt" {
 vpc_id = aws_vpc.vpc.id
 route {
   cidr_block = "0.0.0.0/0"
   gateway_id = aws_internet_gateway.igw.id
 }
}

resource "aws_route_table_association" "a" {
 subnet_id      = aws_subnet.subnet_a.id
 route_table_id = aws_route_table.rt.id
}

resource "aws_route_table_association" "b" {
 subnet_id      = aws_subnet.subnet_b.id
 route_table_id = aws_route_table.rt.id
}
