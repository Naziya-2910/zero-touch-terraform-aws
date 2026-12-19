variable "project_name" { type = string }
variable "private_subnet_ids" { type = list(string) }
variable "app_sg_id" { type = string }
variable "target_group_arn" { type = string }

variable "db_host" { type = string }
variable "db_name" { type = string }
variable "db_secret_arn" { type = string }

variable "instance_type" {
  type    = string
  default = "t3.micro"
}
