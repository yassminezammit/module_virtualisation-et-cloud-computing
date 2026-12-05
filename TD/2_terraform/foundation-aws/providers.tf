terraform {
 required_providers {
   aws = {
     source = "hashicorp/aws"
   }
 }
}

provider "aws" {
 region     = "eu-west-3"
 access_key = "patate"
 secret_key = "patate"

 skip_credentials_validation = true
 skip_requesting_account_id  = true
 skip_metadata_api_check     = true
}
