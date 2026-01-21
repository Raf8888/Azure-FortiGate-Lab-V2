param location string
param vmName string
param adminUsername string
@secure()
param adminPassword string
param imageSku string = 'fortinet_fg-vm_payg_2023'
param vmSize string = 'Standard_F4s_v2'
param subnetIds object // Expecting { external: 'id', internal: 'id', hasync: 'id', mgmt: 'id' }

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

// Cloud-Init / UserData Config
var customData = format('''
config system admin
    edit "{0}"
        set password {1}
    next
end
config system interface
    edit "port1"
        set mode dhcp
        set allowaccess ping https ssh
    next
    edit "port2"
        set mode dhcp
        set allowaccess ping https ssh
        set defaultgw disable
    next
    edit "port3"
        set mode dhcp
        set allowaccess ping https ssh
        set defaultgw disable
    next
    edit "port4"
        set mode dhcp
        set allowaccess ping https ssh
        set defaultgw disable
    next
end
config firewall policy
    edit 1
        set name "Allow-All"
        set srcintf "any"
        set dstintf "any"
        set srcaddr "all"
        set dstaddr "all"
        set action accept
        set schedule "always"
        set service "ALL"
        set logtraffic all
        set nat enable
    next
end
config user local
    edit "vpnuser"
        set type password
        set passwd "VpnUser123!"
    next
end
config user group
    edit "SSL_VPN_Group"
    set member "vpnuser"
    next
end
config vpn ssl settings
    set servercert "Fortinet_Factory"
    set tunnel-ip-pools "SSLVPN_TUNNEL_ADDR1"
    set source-interface "port1"
    set source-address "all"
    set default-portal "full-access"
    set port 8443
end
config vpn ssl web portal
    edit "full-access"
        set tunnel-mode enable
        set ip-pools "SSLVPN_TUNNEL_ADDR1"
        set split-tunneling disable
    next
end
config firewall address
    edit "SSLVPN_TUNNEL_ADDR1"
        set type iprange
        set start-ip 10.210.1.1
        set end-ip 10.210.1.10
    next
end
config firewall policy
    edit 2
        set name "SSL-VPN-to-LAN"
        set srcintf "ssl.root"
        set dstintf "port2"
        set srcaddr "all"
        set dstaddr "all"
        set groups "SSL_VPN_Group"
        set action accept
        set schedule "always"
        set service "ALL"
        set logtraffic all
        set nat enable
    next
end
''', adminUsername, adminPassword)

resource vm 'Microsoft.Compute/virtualMachines@2023-03-01' = {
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
      customData: base64(customData)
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
        {
          id: nicInt.id
          properties: {
            primary: false
          }
        }
        {
          id: nicHasync.id
          properties: {
            primary: false
          }
        }
        {
          id: nicMgmt.id
          properties: {
            primary: false
          }
        }
      ]
    }
  }
}

output publicIpMgmt string = publicIpMgmt.properties.ipAddress
output publicIpExt string = publicIpExt.properties.ipAddress
output vmId string = vm.id
