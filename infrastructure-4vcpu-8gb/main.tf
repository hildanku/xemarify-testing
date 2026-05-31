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
  name       = "${var.project_name}-4vcpu-key"
  public_key = file(var.ssh_public_key_path)
}

resource "digitalocean_droplet" "app_server" {
  name   = "${var.project_name}-4vcpu-app"
  region = var.region
  size   = var.app_server_size
  image  = var.droplet_image

  user_data = <<-EOF
              #cloud-config
              package_update: true
              package_upgrade: true
              EOF

  ssh_keys = [digitalocean_ssh_key.default.fingerprint]

  tags = ["4vcpu", "xemarify", "skripsi"]

  lifecycle {
    create_before_destroy = true
  }
}

resource "digitalocean_firewall" "app_server" {
  name = "${var.project_name}-4vcpu-firewall"

  droplet_ids = [digitalocean_droplet.app_server.id]

  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = var.ssh_allowed_ips
  }

  inbound_rule {
    protocol         = "tcp"
    port_range       = "80"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  inbound_rule {
    protocol         = "tcp"
    port_range       = "443"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  inbound_rule {
    protocol         = "tcp"
    port_range       = "8089"
    source_addresses = var.api_allowed_ips
  }

  inbound_rule {
    protocol         = "tcp"
    port_range       = "3000"
    source_addresses = var.web_allowed_ips
  }

  inbound_rule {
    protocol         = "tcp"
    port_range       = "1514"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  inbound_rule {
    protocol         = "tcp"
    port_range       = "1515"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  inbound_rule {
    protocol         = "tcp"
    port_range       = "55000"
    source_addresses = var.api_allowed_ips
  }

  inbound_rule {
    protocol         = "tcp"
    port_range       = "5601"
    source_addresses = var.web_allowed_ips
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