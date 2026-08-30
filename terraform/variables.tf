variable "aws_region" {
  description = "AWS region for deployment"
  type        = string
  default     = "ap-south-1"
}

variable "app_vpc_cidr" {
  description = "CIDR block for the app VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "data_vpc_cidr" {
  description = "CIDR block for the data VPC"
  type        = string
  default     = "10.1.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR for the public subnet (web tier)"
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR for the private subnet (app tier)"
  type        = string
  default     = "10.0.2.0/24"
}

variable "data_subnet_cidr_a" {
  description = "CIDR for the data subnet AZ-a (RDS)"
  type        = string
  default     = "10.1.1.0/24"
}

variable "data_subnet_cidr_b" {
  description = "CIDR for the data subnet AZ-b (RDS requires 2 AZs)"
  type        = string
  default     = "10.1.2.0/24"
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = "nimbuscart"
}

variable "db_user" {
  description = "Database master username"
  type        = string
  default     = "nimbuscart"
}

variable "db_password" {
  description = "Database master password"
  type        = string
  sensitive   = true
  default     = "NimbusCart2026!"
}

variable "key_name" {
  description = "Name of the SSH key pair"
  type        = string
  default     = "webserver"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "key_file" {
  description = "Path to the SSH private key file"
  type        = string
  default     = "~/Downloads/webserver.pem"
}
