data "azurerm_resource_group" "lab" {
  name = "rg-terraform-git-test"
}

resource "azurerm_virtual_network" "lab" {
  name                = "vnet-terraform-git-test"
  location            = data.azurerm_resource_group.lab.location
  resource_group_name = data.azurerm_resource_group.lab.name
  address_space       = ["10.50.0.0/16"]

  tags = {
    environment = "lab"
    managed_by  = "terraform"
  }
}
