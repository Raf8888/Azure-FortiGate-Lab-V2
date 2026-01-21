# configure-vpn.ps1
# Configures Site-to-Site IPsec VPN using Azure VM RunCommand
$ErrorActionPreference = 'Stop'
$scriptDir = $PSScriptRoot

# Load Config
$hq = Get-Content "$scriptDir\..\config\hq-site.json" -Raw | ConvertFrom-Json
$branch = Get-Content "$scriptDir\..\config\branch-site.json" -Raw | ConvertFrom-Json

$psk = "FortinetLabPSK123!" 

Write-Host "Fetching Public IPs..." -ForegroundColor Cyan
try {
    $hqPip = az network public-ip show -g $hq.resourceGroupName -n "fgt-hq-01-pip-ext" --query ipAddress -o tsv
    $hqMgmt = az network public-ip show -g $hq.resourceGroupName -n "fgt-hq-01-pip-mgmt" --query ipAddress -o tsv
    
    $brPip = az network public-ip show -g $branch.resourceGroupName -n "fgt-branch-01-pip-ext" --query ipAddress -o tsv
    $brMgmt = az network public-ip show -g $branch.resourceGroupName -n "fgt-branch-01-pip-mgmt" --query ipAddress -o tsv
}
catch {
    Write-Error "Failed to get IPs. Is deployment complete?"
    exit 1
}

Write-Host "HQ External: $hqPip"
Write-Host "Branch External: $brPip"

# HQ Config Generaton
$hqConfigContent = @"
config vpn ipsec phase1-interface
    edit "to-branch"
        set interface "port1"
        set peertype any
        set net-device disable
        set proposal aes128-sha256
        set remote-gw $brPip
        set psksecret $psk
    next
end
config vpn ipsec phase2-interface
    edit "to-branch"
        set phase1name "to-branch"
        set proposal aes128-sha256
    next
end
config router static
    edit 2
        set dst $branch.vnetCidr
        set device "to-branch"
    next
end
config firewall policy
    edit 3
        set name "VPN-to-Branch"
        set srcintf "any"
        set dstintf "to-branch"
        set srcaddr "all"
        set dstaddr "all"
        set action accept
        set schedule "always"
        set service "ALL"
    next
    edit 4
        set name "Branch-to-VPN"
        set srcintf "to-branch"
        set dstintf "any"
        set srcaddr "all"
        set dstaddr "all"
        set action accept
        set schedule "always"
        set service "ALL"
    next
end
"@

# Branch Config Generation
$brConfigContent = @"
config vpn ipsec phase1-interface
    edit "to-hq"
        set interface "port1"
        set peertype any
        set net-device disable
        set proposal aes128-sha256
        set remote-gw $hqPip
        set psksecret $psk
    next
end
config vpn ipsec phase2-interface
    edit "to-hq"
        set phase1name "to-hq"
        set proposal aes128-sha256
    next
end
config router static
    edit 2
        set dst $hq.vnetCidr
        set device "to-hq"
    next
end
config firewall policy
    edit 3
        set name "VPN-to-HQ"
        set srcintf "any"
        set dstintf "to-hq"
        set srcaddr "all"
        set dstaddr "all"
        set action accept
        set schedule "always"
        set service "ALL"
    next
    edit 4
        set name "HQ-to-VPN"
        set srcintf "to-hq"
        set dstintf "any"
        set srcaddr "all"
        set dstaddr "all"
        set action accept
        set schedule "always"
        set service "ALL"
    next
end
"@

function Apply-FgtConfigRunCommand {
    param($RgName, $VmName, $ConfigContent)
    Write-Host "Applying config to $VmName in $RgName..." -ForegroundColor Yellow
    
    # Escape for shell
    # We construct a wrapper script that writes the config to a file and executes it
    $script = @"
cat > /tmp/vpn_config.conf <<'EOF'
$ConfigContent
EOF
/opt/fortinet/fortimanager/bin/cli -f /tmp/vpn_config.conf
"@
    
    az vm run-command invoke `
        -g $RgName -n $VmName `
        --command-id RunShellScript `
        --scripts "$script" `
        -o json | Out-Null
        
    Write-Host "Config Applied." -ForegroundColor Green
}

Apply-FgtConfigRunCommand -RgName $hq.resourceGroupName -VmName "fgt-hq-01" -ConfigContent $hqConfigContent
Apply-FgtConfigRunCommand -RgName $branch.resourceGroupName -VmName "fgt-branch-01" -ConfigContent $brConfigContent
