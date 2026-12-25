variable "name" {
  description = "Name prefix"
  type        = string
}

variable "project_tag" {
  description = "Value of the Project cost-allocation tag the budget filters on"
  type        = string
}

variable "cluster_name" {
  type = string
}

variable "service_name" {
  type = string
}

variable "alb_arn_suffix" {
  type = string
}

variable "target_group_arn_suffix" {
  type = string
}

variable "log_group_name" {
  type = string
}

variable "alert_email" {
  description = "Email for alarm notifications. Leave empty to skip"
  type        = string
  default     = ""
}

variable "budget_email" {
  description = "Email for budget alerts. Leave empty to skip the budget"
  type        = string
  default     = ""
}

variable "monthly_budget_usd" {
  description = "Monthly cost limit for resources tagged with this project"
  type        = number
  default     = 25
}

variable "max_5xx_per_5m" {
  description = "5xx responses allowed in 5 minutes before alarming"
  type        = number
  default     = 5
}

variable "p95_latency_seconds" {
  description = "p95 latency alarm threshold in seconds"
  type        = number
  default     = 0.5
}
