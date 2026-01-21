# deploy-imperative.ps1
# Deploys HQ and Branch sites to separate Resource Groups imperatively
$ErrorActionPreference = 'Stop'
$scriptDir = $PSScriptRoot

# Load Config
$global = Get-Content "$scriptDir\..\config\global.json" -Raw | ConvertFrom-Json
$hq = Get-Content "$scriptDir\..\config\hq-site.json" -Raw | ConvertFrom-Json
$branch = Get-Content "$scriptDir\..\config\branch-site.json" -Raw | ConvertFrom-Json

$location = $global.location
$templateFile = "$scriptDir\site.bicep"

Write-Host "Starting Imperative Deployment..." -ForegroundColor Green

# 1. HQ Site
$hqRg = $hq.resourceGroupName
Write-Host "Deploying HQ Site to $hqRg..." -ForegroundColor Cyan
az group create -n $hqRg -l $location

$hqParams = @{
    '$schema'      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#"
    contentVersion = "1.0.0.0"
    parameters     = @{
        siteName      = @{ value = "HQ" }
        location      = @{ value = $location }
        vnetName      = @{ value = $hq.vnetName }
        vnetCidr      = @{ value = $hq.vnetCidr }
        subnets       = @{ value = $hq.subnets }
        adminUsername = @{ value = $global.adminUsername }
        adminPassword = @{ value = $global.adminPassword }
        vmSize        = @{ value = $global.vmSize }
        fgtImageSku   = @{ value = $global.fgtImageSku }
    }
}
$hqParamsFile = Join-Path $env:TEMP "hq.params.json"
$hqParams | ConvertTo-Json -Depth 10 | Set-Content $hqParamsFile

az deployment group create `
    --name "hq-deploy" `
    --resource-group $hqRg `
    --template-file $templateFile `
    --parameters "@$hqParamsFile" `
    --output table

if ($LASTEXITCODE -ne 0) { throw "HQ Deployment Failed" }
Remove-Item $hqParamsFile -ErrorAction SilentlyContinue

# 2. Branch Site
$brRg = $branch.resourceGroupName
Write-Host "Deploying Branch Site to $brRg..." -ForegroundColor Cyan
az group create -n $brRg -l $location

$brParams = @{
    '$schema'      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#"
    contentVersion = "1.0.0.0"
    parameters     = @{
        siteName      = @{ value = "Branch" }
        location      = @{ value = $location }
        vnetName      = @{ value = $branch.vnetName }
        vnetCidr      = @{ value = $branch.vnetCidr }
        subnets       = @{ value = $branch.subnets }
        adminUsername = @{ value = $global.adminUsername }
        adminPassword = @{ value = $global.adminPassword }
        vmSize        = @{ value = $global.vmSize }
        fgtImageSku   = @{ value = $global.fgtImageSku }
    }
}
$brParamsFile = Join-Path $env:TEMP "branch.params.json"
$brParams | ConvertTo-Json -Depth 10 | Set-Content $brParamsFile

az deployment group create `
    --name "branch-deploy" `
    --resource-group $brRg `
    --template-file $templateFile `
    --parameters "@$brParamsFile" `
    --output table

if ($LASTEXITCODE -ne 0) { throw "Branch Deployment Failed" }
Remove-Item $brParamsFile -ErrorAction SilentlyContinue

Write-Host "Infrastructure Deployed. Configuring VPN..." -ForegroundColor Magenta

# 3. Configure VPN
& "$scriptDir\configure-vpn.ps1"

Write-Host "Full Deployment Complete!" -ForegroundColor Green
