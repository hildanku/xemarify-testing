# Infrastructure — Wazuh Manager (2 vCPU / 4 GB RAM)

Tofu config untuk provision droplet Wazuh manager untuk Phase 4 VU Overhead Test.

## Spec

| Droplet | Size | vCPU | RAM | Disk | Image |
|---------|------|------|-----|------|-------|
| Wazuh manager | `s-2vcpu-4gb` | 2 | 4 GB | 80 GB | Ubuntu 22.04 |

**Catatan:** 2vCPU/4GB = minimum requirement Wazuh -> apples-to-apples dengan Xemarify manager (sama spec).


## Firewall ports (Wazuh)

| Port | Protocol | Fungsi |
|------|----------|--------|
| 22 | TCP | SSH |
| 443 | TCP | Wazuh dashboard (HTTPS) |
| 1514 | TCP | Wazuh agent communication (encrypted) |
| 1515 | TCP | Wazuh agent enrollment/registration |
| 55000 | TCP | Wazuh REST API |
| 5601 | TCP | OpenSearch/Wazuh dashboard UI |

## Cara pakai

```bash
cd xemarify-testing/infrastructure-fix-2vcpu-4gbram-wazuh

# 1. Copy tfvars example, isi credentials
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars: isi do_token + ssh_public_key_path (pakai key yang sama dengan PPDB/K6)

# 2. Init
tofu init

# 3. Plan
tofu plan

# 4. Apply
tofu apply

# 5. Catat IP dari output
tofu output wazuh_manager_public_ip
```

## Setelah provision

1. SSH ke droplet: `ssh root@<IP>`
2. Install Wazuh manager (ikuti docs resmi Wazuh)
3. Setup agent enrollment password
4. Di PPDB droplet: uninstall Xemarify agent, install Wazuh agent, enroll ke manager ini
5. Verifikasi enrollment: `/var/ossec/bin/agent_control -l` di manager

## Cleanup

```bash
# Destroy droplet setelah pengujian selesai (hemat biaya)
tofu destroy
```
