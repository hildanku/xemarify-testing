output "k6_runner_id" {
  description = "ID of the K6 runner VM"
  value       = digitalocean_droplet.k6_runner.id
}

output "k6_runner_public_ip" {
  description = "Public IP address of the K6 runner VM"
  value       = digitalocean_droplet.k6_runner.ipv4_address
}

output "ssh_command" {
  description = "SSH command to connect to the K6 runner"
  value       = "ssh root@${digitalocean_droplet.k6_runner.ipv4_address}"
}