# Azure FortiGate Lab Guide

## 1. Toplogy Overview

```
      INTERNET
         |
    +----+----+                       +----+----+
    | HQ FGT  |  <== IPSEC VPN ==>    | BR FGT  |
    | (Site A)|                       | (Site B)|
    +----+----+                       +----+----+
         |Port2 (Int)                      |Port2 (Int)
    +----+----+                       +----+----+
    | HQ VM   |                       | BR VM   |
    | 10.0.2.x|                       | 10.200.2|
    +---------+                       +---------+
```

## 2. IP Addressing
| Site | Subnet | CIDR | Purpose |
|---|---|---|---|
| **HQ** | Mgmt | 10.0.4.0/24 | Management (HTTPS/SSH) |
| | External | 10.0.1.0/24 | WAN / VPN Endpoint |
| | Internal | 10.0.2.0/24 | Protected workload (Linux VM) |
| **Branch** | Mgmt | 10.200.4.0/24 | Management |
| | External | 10.200.1.0/24 | WAN / VPN Endpoint |
| | Internal | 10.200.2.0/24 | Protected workload (Linux VM) |

## 3. Deployment Steps

### Step 1: Login to Azure
```bash
az login
az account set --subscription "<Your-Subscription-ID>"
```

### Step 2: Deploy Bicep Resources
```bash
cd scripts
az deployment sub create \
  --name "afv2-deploy" \
  --location eastus \
  --template-file main.bicep
```
*Wait approximately 10-15 minutes for resources to provision and FortiGates to bootstrap.*

## 4. Access & Credentials
**Unified Credentials:**
- **Username:** `azureadmin`
- **Password:** `Password1234!`

### HQ FortiGate
- **Management UI:** `https://<HQ-Mgmt-Public-IP>`
- **SSH:** `ssh azureadmin@<HQ-Mgmt-Public-IP>`

### Branch FortiGate
- **Management UI:** `https://<Branch-Mgmt-Public-IP>`
- **SSH:** `ssh azureadmin@<Branch-Mgmt-Public-IP>`

## 5. Verification & Self-Healing
Run the included verification script to check connectivity between HQ and Branch VMs.

```powershell
# From the root directory or scripts directory
.\scripts\verify-lab.ps1
```

**Expected Output:**
> [PASS] Connectivity Established.
> Lab is healthy!

If the VPN is down, the script will attempt to trigger a self-healing action (Simulated in this version, or via API reset in production).

## 6. Manual Testing
To manually test ping via SSH (if you have setup access through FGT):
```bash
ssh azureadmin@<HQ-Mgmt-IP> "execute ping 10.200.2.4"
```
