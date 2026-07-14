resource "digitalocean_droplet" "k6_runner" {
  count  = var.k6_runner_enabled ? 1 : 0
  name   = "${var.project_name}-fix-k6-runner"
  region = var.k6_runner_region != "" ? var.k6_runner_region : var.region
  size   = var.k6_runner_size
  image  = var.droplet_image

  user_data = <<-EOF
              #cloud-config
              package_update: true
              package_upgrade: true
              runcmd:
                - curl -fsSL https://dl.k6.io/key.gpg | gpg --dearmor -o /usr/share/keyrings/k6-archive-keyring.gpg
                - echo "deb [signed-by=/usr/share/keyrings/k6-archive-keyring.gpg] https://dl.k6.io/deb stable main" | tee /etc/apt/sources.list.d/k6.list
                - apt-get update
                - apt-get install -y k6 jq
              EOF

  ssh_keys = [digitalocean_ssh_key.default.fingerprint]

  tags = ["k6-runner", "xemarify", "skripsi", "fix"]

  lifecycle {
    create_before_destroy = true
  }
}

resource "digitalocean_firewall" "k6_runner" {
  count = var.k6_runner_enabled ? 1 : 0
  name  = "${var.project_name}-fix-k6-runner-firewall"

  droplet_ids = [digitalocean_droplet.k6_runner[0].id]

  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = var.ssh_allowed_ips
  }

  outbound_rule {
    protocol              = "icmp"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "tcp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "udp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }
}
