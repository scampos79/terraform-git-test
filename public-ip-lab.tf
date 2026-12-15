resource "azurerm_public_ip" "ansible_vm01" {
  name                = "pip-ansible-01"
  location            = "eastus"
  resource_group_name = data.azurerm_resource_group.lab.name

  allocation_method = "Static"
  sku               = "Standard"

  tags = {
    environment = "lab"
    managed_by  = "terraform"
  }
}
