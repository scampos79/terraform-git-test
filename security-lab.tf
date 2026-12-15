resource "azurerm_network_security_group" "ansible_lab" {
  name                = "nsg-ansible-lab"
  location            = "eastus"
  resource_group_name = data.azurerm_resource_group.lab.name

  tags = {
    environment = "lab"
    managed_by  = "terraform"
  }
}

resource "azurerm_subnet_network_security_group_association" "ansible_servers" {
  subnet_id                 = azurerm_subnet.ansible_servers.id
  network_security_group_id = azurerm_network_security_group.ansible_lab.id
}

resource "azurerm_network_security_rule" "allow_ssh" {
  name                        = "Allow-SSH-From-Home"
  priority                    = 100
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = "22"
  source_address_prefix       = var.ssh_source_ip
  destination_address_prefix  = "*"
  resource_group_name         = data.azurerm_resource_group.lab.name
  network_security_group_name = azurerm_network_security_group.ansible_lab.name
}
