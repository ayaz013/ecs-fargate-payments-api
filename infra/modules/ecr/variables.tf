variable "name" {
  description = "Repository name"
  type        = string
}

variable "keep_images" {
  description = "How many images to keep"
  type        = number
  default     = 20
}

variable "force_delete" {
  description = "Allow terraform destroy to delete the repository with images in it"
  type        = bool
  default     = true
}
