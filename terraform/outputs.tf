output "resource_group_name" {
  description = "Azure resource group name."
  value       = azurerm_resource_group.rg.name
}

output "vm_name" {
  description = "Azure VM resource name."
  value       = azurerm_linux_virtual_machine.vm.name
}

output "admin_username" {
  description = "Linux admin username."
  value       = var.admin_username
}

output "public_ip_address" {
  description = "Static public IPv4 address assigned to the VM."
  value       = azurerm_public_ip.pip.ip_address
}

output "public_ip_name" {
  description = "Azure Public IP resource name. This resource is preserved by make stop/start and deleted by terraform destroy."
  value       = azurerm_public_ip.pip.name
}

output "public_ip_id" {
  description = "Azure Public IP resource ID. This resource is preserved by make stop/start and deleted by terraform destroy."
  value       = azurerm_public_ip.pip.id
}

output "public_ip_resource_id" {
  description = "Azure resource ID of the static Public IP resource. Alias kept for Makefile/agent clarity."
  value       = azurerm_public_ip.pip.id
}

output "ssh_command" {
  description = "SSH command for the VM."
  value       = "ssh ${var.admin_username}@${azurerm_public_ip.pip.ip_address}"
}

output "proxmox_url" {
  description = "Proxmox web UI URL if/when Proxmox is installed on the VM. Port 8006 is admin-only."
  value       = "https://${azurerm_public_ip.pip.ip_address}:8006/"
}

output "admin_ports" {
  description = "TCP ports allowed from admin_source_cidrs."
  value       = var.admin_ports
}

output "user_ports" {
  description = "TCP ports allowed from user_8080_source_cidrs."
  value       = var.user_ports
}
