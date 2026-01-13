targetScope = 'subscription'

// Load Configuration
var globalConfig = loadJsonContent('../config/global.json')
var hqConfig = loadJsonContent('../config/hq-site.json')
var branchConfig = loadJsonContent('../config/branch-site.json')

param location string = globalConfig.location
param adminUsername string = globalConfig.adminUsername
@secure()
param adminPassword string = globalConfig.adminPassword

// --------------------------------------------------------
// HQ Site Deployment
// --------------------------------------------------------
resource rgHq 'Microsoft.Resources/resourceGroups@2021-04-01' = {
  name: hqConfig.resourceGroupName
  location: location
}

module hqNetwork 'modules/network.bicep' = {
  scope: rgHq
  name: 'hq-network-deploy'
  params: {
    location: location
    vnetName: hqConfig.vnetName
    vnetAddressPrefix: hqConfig.vnetCidr
    subnets: hqConfig.subnets
  }
}

// Helper to lookup HQ subnet IDs by name
var hqSubnetIds = {
  external: resourceId(hqConfig.resourceGroupName, 'Microsoft.Network/virtualNetworks/subnets', hqConfig.vnetName, 'External')
  internal: resourceId(hqConfig.resourceGroupName, 'Microsoft.Network/virtualNetworks/subnets', hqConfig.vnetName, 'Internal')
  hasync:   resourceId(hqConfig.resourceGroupName, 'Microsoft.Network/virtualNetworks/subnets', hqConfig.vnetName, 'Hasync')
  mgmt:     resourceId(hqConfig.resourceGroupName, 'Microsoft.Network/virtualNetworks/subnets', hqConfig.vnetName, 'Mgmt')
}

// NOTE: We pass the subnet IDs using the module output logic if possible, 
// but since we know the structure, constructing resourceId is robust.
// However, to ensure dependency, we might want to pass outputs. 
// For simplicity in this lab, implicit dependency via 'dependsOn' or using module outputs is better. 
// But here strict resourceId usage requires explicit dependsOn if not using outputs.
// Let's use the module outputs which is cleaner. Even though outputs return an array, we can filter or just assume order.
// To be safe and since we need specific subnets for specific NICs, let's use the resourceId pattern but ensure module dependency.

module hqFgt 'modules/fortigate.bicep' = {
  scope: rgHq
  name: 'hq-fgt-deploy'
  dependsOn: [ hqNetwork ]
  params: {
    location: location
    vmName: 'fgt-hq-01'
    adminUsername: adminUsername
    adminPassword: adminPassword
    imageSku: globalConfig.fgtImageSku
    subnetIds: hqSubnetIds
    // We can inject basic config here or later via API
    customData: '' 
  }
}

module hqVm 'modules/linux-vm.bicep' = {
  scope: rgHq
  name: 'hq-vm-deploy'
  dependsOn: [ hqNetwork ]
  params: {
    location: location
    vmName: 'vm-hq-01'
    subnetId: hqSubnetIds.internal
    adminUsername: adminUsername
    adminPassword: adminPassword
  }
}

// --------------------------------------------------------
// Branch Site Deployment
// --------------------------------------------------------
resource rgBranch 'Microsoft.Resources/resourceGroups@2021-04-01' = {
  name: branchConfig.resourceGroupName
  location: location
}

module branchNetwork 'modules/network.bicep' = {
  scope: rgBranch
  name: 'branch-network-deploy'
  params: {
    location: location
    vnetName: branchConfig.vnetName
    vnetAddressPrefix: branchConfig.vnetCidr
    subnets: branchConfig.subnets
  }
}

var branchSubnetIds = {
  external: resourceId(branchConfig.resourceGroupName, 'Microsoft.Network/virtualNetworks/subnets', branchConfig.vnetName, 'External')
  internal: resourceId(branchConfig.resourceGroupName, 'Microsoft.Network/virtualNetworks/subnets', branchConfig.vnetName, 'Internal')
  hasync:   resourceId(branchConfig.resourceGroupName, 'Microsoft.Network/virtualNetworks/subnets', branchConfig.vnetName, 'Hasync')
  mgmt:     resourceId(branchConfig.resourceGroupName, 'Microsoft.Network/virtualNetworks/subnets', branchConfig.vnetName, 'Mgmt')
}

module branchFgt 'modules/fortigate.bicep' = {
  scope: rgBranch
  name: 'branch-fgt-deploy'
  dependsOn: [ branchNetwork ]
  params: {
    location: location
    vmName: 'fgt-branch-01'
    adminUsername: adminUsername
    adminPassword: adminPassword
    imageSku: globalConfig.fgtImageSku
    subnetIds: branchSubnetIds
  }
}

module branchVm 'modules/linux-vm.bicep' = {
  scope: rgBranch
  name: 'branch-vm-deploy'
  dependsOn: [ branchNetwork ]
  params: {
    location: location
    vmName: 'vm-branch-01'
    subnetId: branchSubnetIds.internal
    adminUsername: adminUsername
    adminPassword: adminPassword
  }
}

output hqFgtMgmtIp string = hqFgt.outputs.publicIpMgmt
output branchFgtMgmtIp string = branchFgt.outputs.publicIpMgmt
