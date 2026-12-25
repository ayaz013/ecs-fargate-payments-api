variable "name" {
  description = "Name prefix"
  type        = string
}

variable "cidr_block" {
  description = "VPC CIDR"
  type        = string
  default     = "10.20.0.0/16"
}

variable "availability_zones" {
  description = "Availability zones to use, pinned so the network never changes when AWS adds a zone (the ALB needs at least 2)"
  type        = list(string)
  validation {
    condition     = length(var.availability_zones) >= 2 && length(var.availability_zones) <= 3
    error_message = "Give 2 or 3 availability zones."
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
