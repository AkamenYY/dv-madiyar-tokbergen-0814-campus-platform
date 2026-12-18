# Personal variant values (CSS4003 final project) are the defaults below.

variable "prefix" {
  description = "Resource name prefix (variant: resource_prefix)"
  type        = string
  default     = "dv-madiyar-tokbergen-0814"
}

variable "region" {
  description = "AWS Academy Learner Lab only allows us-east-1"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "Variant: vpc_cidr"
  type        = string
  default     = "10.240.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.240.1.0/24"
}

variable "private_subnet_cidr" {
  type    = string
  default = "10.240.2.0/24"
}

variable "server_private_ip" {
  description = "Fixed IP of the k3s server, so the agent knows where to join"
  type        = string
  default     = "10.240.1.10"
}

variable "server_instance_type" {
  description = "k3s server: ingress, app replicas, monitoring"
  type        = string
  default     = "t3.large"
}

variable "agent_instance_type" {
  description = "k3s agent in the private subnet: MySQL, ClickHouse, app replicas"
  type        = string
  default     = "t3.medium"
}

variable "instance_profile" {
  description = "Learner Lab cannot create IAM roles: use the existing LabInstanceProfile (LabRole)"
  type        = string
  default     = "LabInstanceProfile"
}

variable "backup_retention_days" {
  description = "Variant: backup_retention_days (S3 lifecycle expiry of MySQL dumps)"
  type        = number
  default     = 7
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention for app logs"
  type        = number
  default     = 7
}

variable "ssh_cidr" {
  description = "Optional emergency SSH source (x.x.x.x/32). Empty = port 22 closed, use SSM Session Manager"
  type        = string
  default     = ""
}
