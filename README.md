# Azure FortiGate Lab V2

A fully automated, self-healing Azure FortiGate VPN Lab environment (HQ and Branch) with distinct separation between logic, configuration, and documentation.

## Features
- **Hub & Spoke Topology**: HQ (10.0.x.x) and Branch (10.200.x.x).
- **Infrastructure as Code**: Modular Bicep scripts separating Logic from Config.
- **Automation**: Self-healing PowerShell script for connectivity verification.
- **Documentation**: Detailed Lab Guide and AI diagram prompts.

## Prerequisites
- Azure CLI (`az login`)
- Bicep CLI

## Quick Start
1.  **Clone the Repo** (if not already local)
2.  **Deploy**
    ```bash
    cd scripts
    az deployment sub create --name "afv2-deploy" --location eastus --template-file main.bicep
    ```
3.  **Verify**
    ```powershell
    .\verify-lab.ps1
    ```

For full details, see [LAB_GUIDE.md](docs/LAB_GUIDE.md) (actually, it's in the root for easier access, see `LAB_GUIDE.md`).
