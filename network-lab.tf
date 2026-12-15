resource "azurerm_virtual_network" "ansible_lab" {
  name                = "vnet-ansible-lab"
  location            = "eastus"
  resource_group_name = data.azurerm_resource_group.lab.name
  address_space       = ["10.60.0.0/16"]

  tags = {
    environment = "lab"
    managed_by  = "terraform"
  }
}

resource "azurerm_subnet" "ansible_servers" {
  name                 = "snet-ansible-servers"
  resource_group_name  = data.azurerm_resource_group.lab.name
  virtual_network_name = azurerm_virtual_network.ansible_lab.name
  address_prefixes     = ["10.60.10.0/24"]
}
