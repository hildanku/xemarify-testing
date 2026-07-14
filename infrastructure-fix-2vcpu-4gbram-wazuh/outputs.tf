output "wazuh_manager_id" {
  description = "ID of the Wazuh manager droplet"
  value       = digitalocean_droplet.wazuh_manager.id
}

output "wazuh_manager_public_ip" {
  description = "Public IP address of the Wazuh manager"
  value       = digitalocean_droplet.wazuh_manager.ipv4_address
}

output "ssh_command" {
  description = "SSH command to connect to the Wazuh manager"
  value       = "ssh root@${digitalocean_droplet.wazuh_manager.ipv4_address}"
}

output "wazuh_urls" {
  description = "Wazuh service URLs"
  value = {
    dashboard = "https://${digitalocean_droplet.wazuh_manager.ipv4_address}:5601"
    api       = "https://${digitalocean_droplet.wazuh_manager.ipv4_address}:55000"
  }
}
