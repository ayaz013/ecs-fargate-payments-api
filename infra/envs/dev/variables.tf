variable "region" {
  description = "AWS region"
  type        = string
  default     = "ap-south-1"
}

variable "project" {
  description = "Project name, used for resource names and the Project cost tag"
  type        = string
  default     = "payments-api"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.20.0.0/16"
}

variable "availability_zones" {
  description = "Availability zones for the VPC subnets (must belong to var.region)"
  type        = list(string)
  default     = ["ap-south-1a", "ap-south-1b"]
}

variable "image_tag" {
  description = "Container image tag to deploy (the deploy workflow passes the git SHA)"
  type        = string
}

variable "enable_nat_gateway" {
  description = "Run tasks in private subnets behind a NAT gateway (about USD 35/month extra)"
  type        = bool
  default     = false
}

variable "use_fargate_spot" {
  description = "Run tasks on Fargate Spot to save cost"
  type        = bool
  default     = true
}

variable "min_tasks" {
  description = "Minimum running tasks"
  type        = number
  default     = 1
}

variable "max_tasks" {
  description = "Maximum running tasks"
  type        = number
  default     = 3
}

variable "certificate_arn" {
  description = "ACM certificate for HTTPS. Leave empty for HTTP only"
  type        = string
  default     = ""
}

variable "alert_email" {
  description = "Email for alarms and budget alerts. Leave empty to skip both"
  type        = string
  default     = ""
}

variable "monthly_budget_usd" {
  description = "Monthly budget for this project in USD"
  type        = number
  default     = 25
}
