variable "name" {
  description = "Name prefix"
  type        = string
}

variable "cidr_block" {
  description = "VPC CIDR"
  type        = string
  default     = "10.20.0.0/16"
}

variable "az_count" {
  description = "Number of availability zones (the ALB needs at least 2)"
  type        = number
  default     = 2
  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3."
  }
}

variable "enable_nat_gateway" {
  description = "One NAT gateway so tasks can run in private subnets (about USD 35/month extra)"
  type        = bool
  default     = false
}

variable "enable_flow_logs" {
  description = "Send rejected VPC traffic to CloudWatch Logs"
  type        = bool
  default     = true
}
