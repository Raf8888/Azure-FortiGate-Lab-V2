param location string
param vmName string
param adminUsername string
@secure()
param adminPassword string
param imageSku string = 'fortinet_fg-vm_payg_2023'
param vmSize string = 'Standard_F4s_v2'
param subnetIds object // Expecting { external: 'id', internal: 'id', hasync: 'id', mgmt: 'id' }
param customData string = ''

// Public IP for Management
resource publicIpMgmt 'Microsoft.Network/publicIPAddresses@2021-02-01' = {
  name: '${vmName}-pip-mgmt'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// Public IP for External (VPN)
resource publicIpExt 'Microsoft.Network/publicIPAddresses@2021-02-01' = {
  name: '${vmName}-pip-ext'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource nicExt 'Microsoft.Network/networkInterfaces@2021-02-01' = {
  name: '${vmName}-nic-ext'
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: publicIpExt.id
          }
          subnet: {
            id: subnetIds.external
          }
        }
      }
    ]
    enableIPForwarding: true
  }
}

resource nicInt 'Microsoft.Network/networkInterfaces@2021-02-01' = {
  name: '${vmName}-nic-int'
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: subnetIds.internal
          }
        }
      }
    ]
    enableIPForwarding: true
  }
}

resource nicHasync 'Microsoft.Network/networkInterfaces@2021-02-01' = {
  name: '${vmName}-nic-hasync'
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: subnetIds.hasync
          }
        }
      }
    ]
    enableIPForwarding: true
  }
}

resource nicMgmt 'Microsoft.Network/networkInterfaces@2021-02-01' = {
  name: '${vmName}-nic-mgmt'
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: publicIpMgmt.id
          }
          subnet: {
            id: subnetIds.mgmt
          }
        }
      }
    ]
    enableIPForwarding: true
  }
}

resource vm 'Microsoft.Compute/virtualMachines@2021-03-01' = {
  name: vmName
  location: location
  plan: {
    name: imageSku
    product: 'fortinet_fortigate-vm_v5'
    publisher: 'fortinet'
  }
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: vmName
      adminUsername: adminUsername
      adminPassword: adminPassword
      customData: !empty(customData) ? base64(customData) : null
    }
    storageProfile: {
      imageReference: {
        publisher: 'fortinet'
        offer: 'fortinet_fortigate-vm_v5'
        sku: imageSku
        version: 'latest'
      }
      osDisk: {
        createOption: 'FromImage'
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nicExt.id
          properties: {
            primary: true
          }
        }
        { id: nicInt.id }
        { id: nicHasync.id }
        { id: nicMgmt.id }
      ]
    }
  }
}

output publicIpMgmt string = publicIpMgmt.properties.ipAddress
output publicIpExt string = publicIpExt.properties.ipAddress
output vmId string = vm.id
