# deploy-rest.ps1
# Deploys HQ and Branch using direct REST API calls to bypass CLI bugs
$ErrorActionPreference = 'Stop'
$scriptDir = $PSScriptRoot

# Load Config
$global = Get-Content "$scriptDir\..\config\global.json" -Raw | ConvertFrom-Json
$hq = Get-Content "$scriptDir\..\config\hq-site.json" -Raw | ConvertFrom-Json
$branch = Get-Content "$scriptDir\..\config\branch-site.json" -Raw | ConvertFrom-Json

$templatePath = "$scriptDir\site.json"
if (-not (Test-Path $templatePath)) { throw "site.json not found. Run 'az bicep build --file site.bicep'" }
$templateJson = Get-Content $templatePath -Raw | ConvertFrom-Json

# Get context
Write-Host "Getting Access Token..." -ForegroundColor Cyan
$token = az account get-access-token --query accessToken -o tsv
if (-not $token) { throw "Failed to get token" }
$subId = az account show --query id -o tsv
if (-not $subId) { throw "Failed to get subscription ID" }

$header = @{
    "Authorization" = "Bearer $token"
    "Content-Type"  = "application/json"
}

function Deploy-SiteRest {
    param($RgName, $DeploymentName, $Params)
    
    Write-Host "Creating/Checking Resource Group: $RgName" -ForegroundColor Cyan
    # Create RG
    $rgUrl = "https://management.azure.com/subscriptions/$subId/resourcegroups/$RgName`?api-version=2021-04-01"
    $rgBody = @{ location = $global.location } | ConvertTo-Json
    Invoke-RestMethod -Uri $rgUrl -Method Put -Headers $header -Body $rgBody | Out-Null
    
    Write-Host "Deploying to $RgName (REST)..." -ForegroundColor Yellow
    
    $deployUrl = "https://management.azure.com/subscriptions/$subId/resourcegroups/$RgName/providers/Microsoft.Resources/deployments/$DeploymentName`?api-version=2021-04-01"
    
    $body = @{
        properties = @{
            mode       = "Incremental"
            template   = $templateJson
            parameters = $Params
        }
    }
    
    # Needs depth for template
    $jsonBody = $body | ConvertTo-Json -Depth 20
    
    try {
        $res = Invoke-RestMethod -Uri $deployUrl -Method Put -Headers $header -Body $jsonBody
        Write-Host "Deployment Accepted. ProvisioningState: $($res.properties.provisioningState)" -ForegroundColor Green
        
        # Poll for completion?
        # The prompt says synchronous deployment. We can implement basic polling.
        # But for valid lab, maybe just wait 2 mins or check status loop.
        Write-Host "Waiting for deployment to complete (Polling)..." -ForegroundColor Gray
        $status = "Running"
        while ($status -eq "Running" -or $status -eq "Accepted") {
            Start-Sleep -Seconds 15
            $check = Invoke-RestMethod -Uri $deployUrl -Method Get -Headers $header
            $status = $check.properties.provisioningState
            Write-Host "Status: $status" -ForegroundColor Gray
        }
        
        if ($status -ne "Succeeded") {
            throw "Deployment finished with status: $status"
        }
        Write-Host "Deployment Succeeded!" -ForegroundColor Green
    }
    catch {
        Write-Error "Deployment Failed: $_"
        if ($_.Exception.Response) {
            $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
            Write-Error $reader.ReadToEnd()
        }
        throw
    }
}

# Parameters Construction
function Get-Params {
    param($Site, $Cfg)
    return @{
        siteName      = @{ value = $Site }
        location      = @{ value = $global.location }
        vnetName      = @{ value = $Cfg.vnetName }
        vnetCidr      = @{ value = $Cfg.vnetCidr }
        subnets       = @{ value = $Cfg.subnets }
        adminUsername = @{ value = $global.adminUsername }
        adminPassword = @{ value = $global.adminPassword }
        vmSize        = @{ value = $global.vmSize }
        fgtImageSku   = @{ value = $global.fgtImageSku }
    }
}

# Deploy HQ
Deploy-SiteRest -RgName $hq.resourceGroupName -DeploymentName "hq-deploy-rest" -Params (Get-Params -Site "HQ" -Cfg $hq)

# Deploy Branch
Deploy-SiteRest -RgName $branch.resourceGroupName -DeploymentName "branch-deploy-rest" -Params (Get-Params -Site "Branch" -Cfg $branch)

Write-Host "Infrastructure Deployed. Configuring VPN..." -ForegroundColor Magenta

# Configure VPN
& "$scriptDir\configure-vpn.ps1"

Write-Host "Full Deployment Complete!" -ForegroundColor Green
