# Infrastructure 4vCPU/8GB — Xemarify vs Wazuh Comparison

Droplet untuk pengujian perbandingan Bab IV: **s-4vcpu-8gb** (Wazuh minimum requirements).

## Architecture

- **1 App Server only** (4 vCPU, 8GB RAM) — no agent VMs
- Phase 1: Xemarify deployed on this droplet
- Phase 2: Wazuh deployed on same droplet (Xemarify removed first)

## Firewall Ports

| Port | Service | Phase |
|---|---|---|
| 22 | SSH | Both |
| 80, 443 | HTTP/HTTPS | Both |
| 8089 | Xemarify Manager API | Phase 1 |
| 3000 | Xemarify Web Dashboard | Phase 1 |
| 1514 | Wazuh Agent comm | Phase 2 |
| 1515 | Wazuh Agent registration | Phase 2 |
| 55000 | Wazuh REST API | Phase 2 |
| 5601 | Wazuh Dashboard (fallback) | Phase 2 |

## Setup

```bash
cd infrastructure-4vcpu-8gb

tofu init
tofu plan
tofu apply
```

## Connect

```bash
ssh root@$(tofu output -raw app_server_public_ip)
```

## Service URLs

```bash
tofu output xemarify_urls
tofu output wazuh_urls
```

## Destroy (after testing complete)

```bash
tofu destroy
```

## Cost Estimate

- s-4vcpu-8gb = $48/month
- 2-3 hari test = ~$3-5 total
- Destroy immediately after collecting all data