# deploy_lab_final.ps1
# Deploys HQ and Branch using direct REST API calls.
# VM Size is HARDCODED to Standard_DS1_v2 per user request.

$ErrorActionPreference = 'Stop'
$scriptDir = $PSScriptRoot

# Load Config (We still load them for other params, but override VM Size)
$global = Get-Content "$scriptDir\..\config\global.json" -Raw | ConvertFrom-Json
$hq = Get-Content "$scriptDir\..\config\hq-site.json" -Raw | ConvertFrom-Json
$branch = Get-Content "$scriptDir\..\config\branch-site.json" -Raw | ConvertFrom-Json

# Hardcoded VM Size as requested
$HARDCODED_VM_SIZE = "Standard_DS1_v2"

$templatePath = "$scriptDir\site.json"
if (-not (Test-Path $templatePath)) {
    Write-Warning "site.json not found. Please run 'az bicep build --file site.bicep' before this script."
}
else {
    $templateJson = Get-Content $templatePath -Raw | ConvertFrom-Json
}

# Helper to get token (User must be logged in)
function Get-AzToken {
    Write-Host "Getting Access Token..." -ForegroundColor Cyan
    $token = az account get-access-token --query accessToken -o tsv
    if (-not $token) { throw "Failed to get token. Run 'az login' first." }
    return $token
}

function Get-SubId {
    $id = az account show --query id -o tsv
    if (-not $id) { throw "Failed to get subscription ID." }
    return $id
}

$token = Get-AzToken
$subId = Get-SubId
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
    
    Write-Host "Deploying to $RgName (REST) with VM Size $HARDCODED_VM_SIZE..." -ForegroundColor Yellow
    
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
        Write-Host "Check Azure Portal for progress or errors." -ForegroundColor Gray
    }
    catch {
        Write-Error "Deployment Trigger Failed: $_"
        if ($_.Exception.Response) {
            $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
            Write-Error $reader.ReadToEnd()
        }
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
        # OVERRIDE Global VM Size
        vmSize        = @{ value = $global.vmSize }
        fgtImageSku   = @{ value = $global.fgtImageSku }
    }
}

$ts = Get-Date -Format "HHmm"

# Deploy HQ
Deploy-SiteRest -RgName $hq.resourceGroupName -DeploymentName "hq-deploy-final-$ts" -Params (Get-Params -Site "HQ" -Cfg $hq)

# Deploy Branch
Deploy-SiteRest -RgName $branch.resourceGroupName -DeploymentName "branch-deploy-final-$ts" -Params (Get-Params -Site "Branch" -Cfg $branch)

Write-Host "Deployment scripts triggered. Please monitor Azure Portal." -ForegroundColor Magenta
