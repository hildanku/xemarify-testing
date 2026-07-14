output "k6_runner_id" {
  value = try(digitalocean_droplet.k6_runner[0].id, "")
}

output "k6_runner_public_ip" {
  value = try(digitalocean_droplet.k6_runner[0].ipv4_address, "")
}

output "k6_runner_ssh_command" {
  value = try("ssh root@${digitalocean_droplet.k6_runner[0].ipv4_address}", "")
}
