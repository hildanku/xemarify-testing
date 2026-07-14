variable "do_token" {
  description = "DigitalOcean API token"
  type        = string
  sensitive   = true
}

variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "xemarify"
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "region" {
  description = "DigitalOcean region"
  type        = string
  default     = "sgp1"
}

variable "wazuh_manager_size" {
  description = "Wazuh manager droplet size (2 vCPU, 4GB RAM — Wazuh minimum requirement)"
  type        = string
  default     = "s-2vcpu-4gb"
}

variable "droplet_image" {
  description = "Droplet image"
  type        = string
  default     = "ubuntu-22-04-x64"
}

variable "ssh_allowed_ips" {
  description = "IP addresses allowed to SSH"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "api_allowed_ips" {
  description = "IP addresses allowed to access API endpoints"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "web_allowed_ips" {
  description = "IP addresses allowed to access web interfaces"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}
