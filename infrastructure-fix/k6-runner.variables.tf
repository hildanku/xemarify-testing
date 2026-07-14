variable "k6_runner_enabled" {
  description = "Create a dedicated k6 runner droplet"
  type        = bool
  default     = true
}

variable "k6_runner_size" {
  description = "K6 runner droplet size (1 vCPU, 1GB RAM)"
  type        = string
  default     = "s-1vcpu-1gb"
}

variable "k6_runner_region" {
  description = "Optional region override for k6 runner (empty = same as main region)"
  type        = string
  default     = ""
}
