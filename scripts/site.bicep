// site.bicep
// Orchestrates a single site (Network + FGT + VM) deployment at RG scope
param location string
param siteName string
param vnetName string
param vnetCidr string
param subnets array
param adminUsername string
@secure()
param adminPassword string
param vmSize string
param fgtImageSku string

// 1. Network
module network 'modules/network.bicep' = {
  name: '${siteName}-network'
  params: {
    location: location
    vnetName: vnetName
    vnetAddressPrefix: vnetCidr
    subnets: subnets
  }
}

// 2. Subnet IDs Lookups
// Network module doesn't output subnet IDs easily (it outputs array).
// We construct IDs manually as we know the naming convention, OR we update network module.
// Updating network module to output a map is cleaner but requires array iteration.
// Constructing resourceId is robust at RG scope.

var subnetIds = {
  external: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'External')
  internal: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'Internal')
  hasync:   resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'Hasync')
  mgmt:     resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'Mgmt')
}

// 3. FortiGate
module fgt 'modules/fortigate.bicep' = {
  name: '${siteName}-fgt'
  dependsOn: [ network ]
  params: {
    location: location
    vmName: 'fgt-${toLower(siteName)}-01'
    adminUsername: adminUsername
    adminPassword: adminPassword
    imageSku: fgtImageSku
    vmSize: vmSize
    subnetIds: subnetIds
  }
}

// 4. Test VM
module vm 'modules/linux-vm.bicep' = {
  name: '${siteName}-vm'
  dependsOn: [ network ]
  params: {
    location: location
    vmName: 'vm-${toLower(siteName)}-01'
    adminUsername: adminUsername
    adminPassword: adminPassword
    subnetId: subnetIds.internal
  }
}

output fgtMgmtIp string = fgt.outputs.publicIpMgmt
output fgtExtIp string = fgt.outputs.publicIpExt
