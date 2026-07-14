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
  name       = "${var.project_name}-xemarify-key"
  public_key = file(var.ssh_public_key_path)
}

# VM-PPDB-xemarify: target diukur, ada Xemarify agent
resource "digitalocean_droplet" "ppdb" {
  name   = "${var.project_name}-xemarify-ppdb"
  region = var.region
  size   = "s-2vcpu-2gb"
  image  = var.droplet_image

  user_data = <<-EOF
              #cloud-config
              package_update: true
              package_upgrade: true
              runcmd:
                - curl -fsSL https://get.docker.com | sh
                - systemctl enable docker
                - systemctl start docker
                - curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
                - chmod +x /usr/local/bin/docker-compose
              EOF

  ssh_keys = [digitalocean_ssh_key.default.fingerprint]
  tags     = ["xemarify", "ppdb", "skripsi"]

  lifecycle {
    create_before_destroy = true
  }
}

resource "digitalocean_firewall" "ppdb" {
  name        = "${var.project_name}-xemarify-ppdb-firewall"
  droplet_ids = [digitalocean_droplet.ppdb.id]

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

# VM-Manager-Xemarify: Xemarify manager (Docker Compose)
resource "digitalocean_droplet" "manager" {
  name   = "${var.project_name}-xemarify-manager"
  region = var.region
  size   = "s-2vcpu-4gb"
  image  = var.droplet_image

  user_data = <<-EOF
              #cloud-config
              package_update: true
              package_upgrade: true
              runcmd:
                - curl -fsSL https://get.docker.com | sh
                - systemctl enable docker
                - systemctl start docker
                - curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
                - chmod +x /usr/local/bin/docker-compose
              EOF

  ssh_keys = [digitalocean_ssh_key.default.fingerprint]
  tags     = ["xemarify", "manager", "skripsi"]

  lifecycle {
    create_before_destroy = true
  }
}

resource "digitalocean_firewall" "manager" {
  name        = "${var.project_name}-xemarify-manager-firewall"
  droplet_ids = [digitalocean_droplet.manager.id]

  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = var.ssh_allowed_ips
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

  # Prometheus metrics (internal scraping)
  inbound_rule {
    protocol         = "tcp"
    port_range       = "9090"
    source_addresses = var.api_allowed_ips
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

# VM-K6: load generator terpisah
resource "digitalocean_droplet" "k6_runner" {
  name   = "${var.project_name}-xemarify-k6-runner"
  region = var.region
  size   = "s-1vcpu-1gb"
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
  tags     = ["xemarify", "k6-runner", "skripsi"]

  lifecycle {
    create_before_destroy = true
  }
}

resource "digitalocean_firewall" "k6_runner" {
  name        = "${var.project_name}-xemarify-k6-runner-firewall"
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
