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

# SSH Key
resource "digitalocean_ssh_key" "default" {
  name       = "${var.project_name}-fix-key"
  public_key = file(var.ssh_public_key_path)
}

# Manager / SIEM Server (2 vCPU, 4GB RAM)
resource "digitalocean_droplet" "app_server" {
  name   = "${var.project_name}-fix-app"
  region = var.region
  size   = var.app_server_size
  image  = var.droplet_image

  user_data = <<-EOF
              #cloud-config
              package_update: true
              package_upgrade: true
              EOF

  ssh_keys = [digitalocean_ssh_key.default.fingerprint]

  tags = ["fix", "xemarify", "skripsi"]

  lifecycle {
    create_before_destroy = true
  }
}

# Firewall for Manager / SIEM Server
resource "digitalocean_firewall" "app_server" {
  name = "${var.project_name}-fix-firewall"

  droplet_ids = [digitalocean_droplet.app_server.id]

  # SSH
  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = var.ssh_allowed_ips
  }

  # HTTP
  inbound_rule {
    protocol         = "tcp"
    port_range       = "80"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  # HTTPS / Wazuh dashboard
  inbound_rule {
    protocol         = "tcp"
    port_range       = "443"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  # Xemarify manager API
  inbound_rule {
    protocol         = "tcp"
    port_range       = "8089"
    source_addresses = var.api_allowed_ips
  }

  # Xemarify web UI
  inbound_rule {
    protocol         = "tcp"
    port_range       = "3000"
    source_addresses = var.web_allowed_ips
  }

  # Wazuh agent enrollment
  inbound_rule {
    protocol         = "tcp"
    port_range       = "1514"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  # Wazuh agent registration
  inbound_rule {
    protocol         = "tcp"
    port_range       = "1515"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  # Wazuh REST API
  inbound_rule {
    protocol         = "tcp"
    port_range       = "55000"
    source_addresses = var.api_allowed_ips
  }

  # OpenSearch / Kibana dashboard
  inbound_rule {
    protocol         = "tcp"
    port_range       = "5601"
    source_addresses = var.web_allowed_ips
  }

  # Outbound - all traffic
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
