variable "ssh_source_ip" {
  description = "IPV4 publica autorizada para conexiones SSH al laboratorio"
  type        = string
  nullable    = false

  validation {
    condition     = can(cidrhost(var.ssh_source_ip, 0)) && endswith(var.ssh_source_ip, "/32")
    error_message = "La IP de origen debe especificarse en formato IPV4/32."
  }
}

variable "ssh_public_key" {
  description = "Clave publica SSH para acceder a las VMs Linux"
  type        = string
  nullable    = false

  validation {
    condition     = startswith(var.ssh_public_key, "ssh-ed25519 ")
    error_message = "Se requiere una clave publica SSH Ed25519."
  }
}

variable "vm_admin_username" {
  description = "Usuario administrador de las VMs Linux"
  type        = string
  default     = "seba"
}
