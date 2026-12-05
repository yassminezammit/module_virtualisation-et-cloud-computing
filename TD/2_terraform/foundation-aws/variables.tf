variable "region" {
 description = "Région AWS"
 type        = string
 default     = "eu-west-3"
}

variable "instance_type" {
 description = "Taille des VM"
 type        = string
 default     = "t3.micro"
}
