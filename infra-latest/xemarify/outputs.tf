output "ppdb_ip" {
  description = "Public IP of PPDB server (with Xemarify agent)"
  value       = digitalocean_droplet.ppdb.ipv4_address
}

output "ppdb_ssh" {
  description = "SSH command to PPDB server"
  value       = "ssh root@${digitalocean_droplet.ppdb.ipv4_address}"
}

output "manager_ip" {
  description = "Public IP of Xemarify manager"
  value       = digitalocean_droplet.manager.ipv4_address
}

output "manager_ssh" {
  description = "SSH command to Xemarify manager"
  value       = "ssh root@${digitalocean_droplet.manager.ipv4_address}"
}

output "k6_runner_ip" {
  description = "Public IP of K6 runner"
  value       = digitalocean_droplet.k6_runner.ipv4_address
}

output "k6_runner_ssh" {
  description = "SSH command to K6 runner"
  value       = "ssh root@${digitalocean_droplet.k6_runner.ipv4_address}"
}

output "xemarify_urls" {
  description = "Xemarify service URLs"
  value = {
    manager_api = "http://${digitalocean_droplet.manager.ipv4_address}:8089"
    web_ui      = "http://${digitalocean_droplet.manager.ipv4_address}:3000"
  }
}

output "ppdb_url" {
  description = "PPDB app URL"
  value       = "http://${digitalocean_droplet.ppdb.ipv4_address}"
}
