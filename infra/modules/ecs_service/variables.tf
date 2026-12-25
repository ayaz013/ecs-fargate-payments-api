variable "name" {
  description = "Name prefix for the cluster, service, load balancer and roles"
  type        = string
}

variable "environment" {
  description = "Environment name passed to the container"
  type        = string
}

variable "vpc_id" {
  description = "VPC to run in"
  type        = string
}

variable "public_subnet_ids" {
  description = "Subnets for the load balancer"
  type        = list(string)
}

variable "task_subnet_ids" {
  description = "Subnets for the tasks"
  type        = list(string)
}

variable "assign_public_ip" {
  description = "Give tasks a public IP (needed in public subnets without a NAT gateway)"
  type        = bool
}

variable "image" {
  description = "Full container image reference"
  type        = string
}

variable "app_version" {
  description = "Version string shown by GET /version"
  type        = string
}

variable "container_port" {
  description = "Port the container listens on"
  type        = number
  default     = 8080
}

variable "cpu" {
  description = "Fargate task CPU units"
  type        = number
  default     = 256
}

variable "memory" {
  description = "Fargate task memory in MiB"
  type        = number
  default     = 512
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

variable "cpu_target_percent" {
  description = "Average CPU the autoscaler aims for"
  type        = number
  default     = 60
}

variable "use_fargate_spot" {
  description = "Run on Fargate Spot (up to 70% cheaper, tasks can be interrupted)"
  type        = bool
  default     = true
}

variable "certificate_arn" {
  description = "ACM certificate ARN. Leave empty for HTTP only"
  type        = string
  default     = ""
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention"
  type        = number
  default     = 14
}
