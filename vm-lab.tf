resource "azurerm_network_interface" "ansible_vm01" {
  name                = "nic-ansible-01"
  location            = "eastus"
  resource_group_name = data.azurerm_resource_group.lab.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.ansible_servers.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.ansible_vm01.id
  }

  tags = {
    environment = "lab"
    managed_by  = "terraform"
  }
}

resource "azurerm_linux_virtual_machine" "ansible_vm01" {
  name                = "vm-ansible-01"
  location            = "eastus"
  resource_group_name = data.azurerm_resource_group.lab.name
  size                = "Standard_B2als_v2"

  admin_username                  = var.vm_admin_username
  disable_password_authentication = true

  network_interface_ids = [
    azurerm_network_interface.ansible_vm01.id
  ]

  admin_ssh_key {
    username   = var.vm_admin_username
    public_key = var.ssh_public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    disk_size_gb         = 32
  }

  source_image_reference {
    publisher = "Debian"
    offer     = "debian-13"
    sku       = "13-gen2"
    version   = "latest"
  }

  tags = {
    environment = "lab"
    managed_by  = "terraform"
  }
}
