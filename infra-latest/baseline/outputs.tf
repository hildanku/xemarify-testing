output "ppdb_ip" {
  description = "Public IP of PPDB server (baseline, no SIEM)"
  value       = digitalocean_droplet.ppdb.ipv4_address
}

output "ppdb_ssh" {
  description = "SSH command to PPDB server"
  value       = "ssh root@${digitalocean_droplet.ppdb.ipv4_address}"
}

output "k6_runner_ip" {
  description = "Public IP of K6 runner"
  value       = digitalocean_droplet.k6_runner.ipv4_address
}

output "k6_runner_ssh" {
  description = "SSH command to K6 runner"
  value       = "ssh root@${digitalocean_droplet.k6_runner.ipv4_address}"
}

output "ppdb_url" {
  description = "PPDB app URL"
  value       = "http://${digitalocean_droplet.ppdb.ipv4_address}"
}
