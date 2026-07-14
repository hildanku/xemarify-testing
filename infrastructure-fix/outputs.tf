output "app_server_id" {
  description = "ID of the app server"
  value       = digitalocean_droplet.app_server.id
}

output "app_server_public_ip" {
  description = "Public IP address of the app server"
  value       = digitalocean_droplet.app_server.ipv4_address
}

output "ssh_command" {
  description = "SSH command to connect to the app server"
  value       = "ssh root@${digitalocean_droplet.app_server.ipv4_address}"
}

output "xemarify_urls" {
  description = "Xemarify service URLs"
  value = {
    manager_api = "http://${digitalocean_droplet.app_server.ipv4_address}:8089"
    web         = "http://${digitalocean_droplet.app_server.ipv4_address}:3000"
  }
}

output "wazuh_urls" {
  description = "Wazuh service URLs"
  value = {
    dashboard = "https://${digitalocean_droplet.app_server.ipv4_address}"
    api       = "https://${digitalocean_droplet.app_server.ipv4_address}:55000"
  }
}
