terraform {
  required_version = ">= 1.0"

  required_providers {
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "~> 2.0"
    }
  }
}

provider "digitalocean" {
  token = var.do_token
}

resource "digitalocean_ssh_key" "default" {
  name       = "${var.project_name}-k6-runner-key"
  public_key = file(var.ssh_public_key_path)
}

resource "digitalocean_droplet" "k6_runner" {
  name   = "${var.project_name}-k6-runner"
  region = var.region
  size   = var.k6_runner_size
  image  = var.droplet_image

  user_data = <<-EOF
              #cloud-config
              package_update: true
              package_upgrade: true
              EOF

  ssh_keys = [digitalocean_ssh_key.default.fingerprint]

  tags = ["k6-runner", "xemarify", "skripsi"]

  lifecycle {
    create_before_destroy = true
  }
}

resource "digitalocean_firewall" "k6_runner" {
  name = "${var.project_name}-k6-runner-firewall"

  droplet_ids = [digitalocean_droplet.k6_runner.id]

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