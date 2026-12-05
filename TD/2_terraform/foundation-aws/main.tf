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
# Pare-feu des VM (équivalent du firewall GCP)
resource "aws_security_group" "web" {
 name   = "td-web-sg"
 vpc_id = aws_vpc.vpc.id

 ingress {
   from_port   = 22
   to_port     = 22
   protocol    = "tcp"
   cidr_blocks = ["0.0.0.0/0"]
 }
 ingress {
   from_port   = 80
   to_port     = 80
   protocol    = "tcp"
   cidr_blocks = ["0.0.0.0/0"]
 }
 egress {
   from_port   = 0
   to_port     = 0
   protocol    = "-1"
   cidr_blocks = ["0.0.0.0/0"]
 }
}

# VM (count = 2 pour la haute disponibilité, une par zone)
resource "aws_instance" "vm" {
 count                  = 2
 ami                    = "ami-01d21b7be69801c2f"
 instance_type          = "t3.micro"
 subnet_id              = element([aws_subnet.subnet_a.id, aws_subnet.subnet_b.id], count.index)
 vpc_security_group_ids = [aws_security_group.web.id]
 tags                   = { Name = "td-vm-${count.index}" }
}
# Pare-feu des VM (équivalent du firewall GCP)
resource "aws_security_group" "web" {
 name   = "td-web-sg"
 vpc_id = aws_vpc.vpc.id

 ingress {
   from_port   = 22
   to_port     = 22
   protocol    = "tcp"
   cidr_blocks = ["0.0.0.0/0"]
 }
 ingress {
   from_port   = 80
   to_port     = 80
   protocol    = "tcp"
   cidr_blocks = ["0.0.0.0/0"]
 }
 egress {
   from_port   = 0
   to_port     = 0
   protocol    = "-1"
   cidr_blocks = ["0.0.0.0/0"]
 }
}

# VM (count = 2 pour la haute disponibilité, une par zone)
resource "aws_instance" "vm" {
 count                  = 2
 ami                    = "ami-01d21b7be69801c2f"
 instance_type          = "t3.micro"
 subnet_id              = element([aws_subnet.subnet_a.id, aws_subnet.subnet_b.id], count.index)
 vpc_security_group_ids = [aws_security_group.web.id]
 tags                   = { Name = "td-vm-${count.index}" }
}
