variable "name" { type = string }
variable "cidr" { type = string }
variable "azs" { type = list(string) }
variable "cluster_name" { type = string }
variable "single_nat_gateway" {
  type    = bool
  default = false
}
