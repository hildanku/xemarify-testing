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
  name       = "${var.project_name}-baseline-key"
  public_key = file(var.ssh_public_key_path)
}

# VM-PPDB-baseline: target diukur, SIEM-free
resource "digitalocean_droplet" "ppdb" {
  name   = "${var.project_name}-baseline-ppdb"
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
  tags     = ["baseline", "ppdb", "xemarify", "skripsi"]

  lifecycle {
    create_before_destroy = true
  }
}

resource "digitalocean_firewall" "ppdb" {
  name        = "${var.project_name}-baseline-ppdb-firewall"
  droplet_ids = [digitalocean_droplet.ppdb.id]

  # SSH
  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = var.ssh_allowed_ips
  }

  # HTTP (PPDB app)
  inbound_rule {
    protocol         = "tcp"
    port_range       = "80"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  # HTTPS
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

# VM-K6: load generator terpisah
resource "digitalocean_droplet" "k6_runner" {
  name   = "${var.project_name}-baseline-k6-runner"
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
  tags     = ["baseline", "k6-runner", "xemarify", "skripsi"]

  lifecycle {
    create_before_destroy = true
  }
}

resource "digitalocean_firewall" "k6_runner" {
  name        = "${var.project_name}-baseline-k6-runner-firewall"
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
