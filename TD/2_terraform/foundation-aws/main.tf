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

# Pare-feu des VM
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
 instance_type          = "var.instance_type"
 subnet_id              = element([aws_subnet.subnet_a.id, aws_subnet.subnet_b.id], count.index)
 vpc_security_group_ids = [aws_security_group.web.id]
 tags                   = { Name = "td-vm-${count.index}" }
}

# Base de données dans le VPC
resource "aws_db_subnet_group" "db" {
 name       = "td-db-subnets"
 subnet_ids = [aws_subnet.subnet_a.id, aws_subnet.subnet_b.id]
}

resource "aws_security_group" "db" {
 name   = "td-db-sg"
 vpc_id = aws_vpc.vpc.id

 ingress {
   from_port       = 5432
   to_port         = 5432
   protocol        = "tcp"
   security_groups = [aws_security_group.web.id]
 }
}

resource "aws_db_instance" "db" {
 identifier             = "td-db"
 engine                 = "postgres"
 instance_class         = "db.t3.micro"
 allocated_storage      = 20
 username               = "appuser"
 password               = "ChangeMe-TD-2026"
 db_subnet_group_name   = aws_db_subnet_group.db.name
 vpc_security_group_ids = [aws_security_group.db.id]
 publicly_accessible    = false
 skip_final_snapshot    = true
}
# DNS
resource "aws_route53_zone" "zone" {
 name = "kiowy.com"
}

resource "aws_route53_record" "app" {
 zone_id = aws_route53_zone.zone.zone_id
 name    = "app.kiowy.com"
 type    = "A"
 ttl     = 300
 records = aws_instance.vm[*].public_ip
}
