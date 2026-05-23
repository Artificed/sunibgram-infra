variable "project" {
  type = string
}

variable "env" {
  type = string
}

variable "repositories" {
  type = set(string)
}

variable "keep_untagged_count" {
  type    = number
  default = 3
}
