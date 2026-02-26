variable "region" {
  type    = string
  default = "us-east-1"
}
variable "name" {
  type    = string
  default = "api"
}
variable "vpc_id" { type = string }
variable "public_subnet_ids" { type = list(string) }
variable "private_subnet_ids" { type = list(string) }
variable "image" {
  type    = string
  default = "123456789012.dkr.ecr.us-east-1.amazonaws.com/api:1.0.0"
}
variable "container_port" {
  type    = number
  default = 8080
}
variable "cpu" {
  type    = number
  default = 512
}
variable "memory" {
  type    = number
  default = 1024
}
variable "desired_count" {
  type    = number
  default = 3
}
