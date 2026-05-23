variable "project" {
  type = string
}

variable "env" {
  type = string
}

variable "github_repo" {
  description = "GitHub repo in owner/name form, e.g. fortino22/sunibgram"
  type        = string
}

variable "github_ref_patterns" {
  description = "Refs allowed to assume the role (sub claim patterns)"
  type        = list(string)
  default     = ["ref:refs/heads/main"]
}

variable "ecr_repository_arns" {
  type = list(string)
}

variable "ec2_instance_arn" {
  type = string
}

variable "create_oidc_provider" {
  description = "Set false if the GitHub OIDC provider already exists in this account"
  type        = bool
  default     = true
}
