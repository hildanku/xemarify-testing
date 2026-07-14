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
  name       = "${var.project_name}-wazuh-key"
  public_key = file(var.ssh_public_key_path)
}

# Wazuh Manager Server (2 vCPU, 4GB RAM) — minimum requirement Wazuh
resource "digitalocean_droplet" "wazuh_manager" {
  name   = "${var.project_name}-wazuh-manager"
  region = var.region
  size   = var.wazuh_manager_size
  image  = var.droplet_image

  user_data = <<-EOF
              #cloud-config
              package_update: true
              package_upgrade: true
              runcmd:
                - curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg
                - echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list
                - apt-get update
                - apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
                - systemctl enable docker
                - systemctl start docker
              EOF

  ssh_keys = [digitalocean_ssh_key.default.fingerprint]

  tags = ["wazuh", "manager", "skripsi", "phase4"]

  lifecycle {
    create_before_destroy = true
  }
}

# Firewall for Wazuh Manager
resource "digitalocean_firewall" "wazuh_manager" {
  name = "${var.project_name}-wazuh-manager-firewall"

  droplet_ids = [digitalocean_droplet.wazuh_manager.id]

  # SSH
  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = var.ssh_allowed_ips
  }

  # Wazuh dashboard (HTTPS)
  inbound_rule {
    protocol         = "tcp"
    port_range       = "443"
    source_addresses = var.web_allowed_ips
  }

  # Wazuh agent communication (encrypted)
  inbound_rule {
    protocol         = "tcp"
    port_range       = "1514"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  # Wazuh agent enrollment/registration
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

  # HTTP Adapter API
  inbound_rule {
    protocol         = "tcp"
    port_range       = "8080"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  # HTTP Adapter metrics
  inbound_rule {
    protocol         = "tcp"
    port_range       = "9090"
    source_addresses = var.api_allowed_ips
  }

  # OpenSearch / Wazuh dashboard UI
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
