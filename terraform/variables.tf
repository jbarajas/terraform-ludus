variable "subscription_id" {
  description = "Azure subscription ID. Required by AzureRM provider v4 for plan/apply. You may also export ARM_SUBSCRIPTION_ID instead."
  type        = string
  default     = null
  nullable    = true
}

variable "project_name" {
  description = "Project tag value."
  type        = string
  default     = "ludus-lab"
}

variable "name_prefix" {
  description = "Prefix used for Azure resource names. Use lowercase letters, numbers, and hyphens."
  type        = string
  default     = "ludus-lab"

  validation {
    condition     = can(regex("^[a-zA-Z0-9-]{3,40}$", var.name_prefix))
    error_message = "name_prefix must be 3-40 characters and contain only letters, numbers, and hyphens."
  }
}

variable "resource_group_name" {
  description = "Optional existing/new resource group name. If null, rg-<name_prefix> is used."
  type        = string
  default     = null
  nullable    = true
}

variable "location" {
  description = "Azure region. Verify Standard_D8s_v3 quota and availability in this region before applying."
  type        = string
  default     = "eastus"
}

variable "vm_size" {
  description = "Nested virtualization-capable VM size. Standard_D8s_v3 is 8 vCPU / 32 GiB RAM."
  type        = string
  default     = "Standard_D8s_v3"
}

variable "admin_username" {
  description = "Linux admin username created by Azure. Defaults to aiqlabs."
  type        = string
  default     = "aiqlabs"

  validation {
    condition     = can(regex("^[a-z_][a-z0-9_-]{0,31}$", var.admin_username))
    error_message = "admin_username must be a valid Linux username."
  }
}

variable "ssh_public_keys" {
  description = "List of SSH public keys allowed for the admin user. Public keys only; never place private keys here."
  type        = list(string)

  validation {
    condition = length(var.ssh_public_keys) > 0 && alltrue([
      for key in var.ssh_public_keys : can(regex("^(ssh-rsa|ssh-ed25519|ecdsa-sha2-nistp256|ecdsa-sha2-nistp384|ecdsa-sha2-nistp521|sk-ssh-ed25519@openssh.com|sk-ecdsa-sha2-nistp256@openssh.com)\\s+", trimspace(key)))
    ])
    error_message = "ssh_public_keys must contain at least one valid OpenSSH public key."
  }
}

variable "admin_source_cidrs" {
  description = "CIDR blocks allowed to reach admin ports. Use /32 for a single IPv4 address. Applies to SSH 22 and Proxmox 8006 by default."
  type        = list(string)

  validation {
    condition = length(var.admin_source_cidrs) > 0 && alltrue([
      for cidr in var.admin_source_cidrs : can(cidrhost(cidr, 0)) && !contains(["0.0.0.0/0", "::/0"], cidr)
    ])
    error_message = "admin_source_cidrs must contain one or more specific CIDR blocks. Do not use 0.0.0.0/0 or ::/0 for admin access."
  }
}

variable "user_8080_source_cidrs" {
  description = "CIDR blocks allowed to reach user-facing service ports. Defaults to none. Use /32 for individual users."
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for cidr in var.user_8080_source_cidrs : can(cidrhost(cidr, 0)) && !contains(["0.0.0.0/0", "::/0"], cidr)
    ])
    error_message = "user_8080_source_cidrs must contain specific CIDR blocks. This lab is designed for whitelisted access, not 0.0.0.0/0."
  }
}

variable "admin_ports" {
  description = "TCP ports reserved for admin CIDRs. Keep 22 and 8006 here unless you intentionally change the admin surface."
  type        = list(number)
  default     = [22, 8006]

  validation {
    condition     = length(var.admin_ports) > 0 && alltrue([for port in var.admin_ports : port > 0 && port < 65536])
    error_message = "admin_ports must contain valid TCP port numbers."
  }
}

variable "user_ports" {
  description = "TCP ports exposed to user_8080_source_cidrs. Defaults to 8080. Add ports here only when they should be user-facing."
  type        = list(number)
  default     = [8080]

  validation {
    condition     = alltrue([for port in var.user_ports : port > 0 && port < 65536])
    error_message = "user_ports must contain valid TCP port numbers."
  }
}

variable "vnet_address_space" {
  description = "Address space for the lab VNet."
  type        = list(string)
  default     = ["10.42.0.0/16"]
}

variable "subnet_address_prefixes" {
  description = "Address prefixes for the VM subnet."
  type        = list(string)
  default     = ["10.42.1.0/24"]
}

variable "public_ip_zones" {
  description = "Optional public IP availability zones. Null avoids zone-specific failures in regions without AZ support. Example: [\"1\", \"2\", \"3\"]."
  type        = list(string)
  default     = null
  nullable    = true
}

variable "enable_accelerated_networking" {
  description = "Enable accelerated networking on the NIC. Standard_D8s_v3 supports this in normal Azure regions."
  type        = bool
  default     = true
}

variable "enable_ip_forwarding" {
  description = "Enable IP forwarding on the NIC. Helpful for nested virtualization/NAT scenarios."
  type        = bool
  default     = true
}

variable "os_disk_size_gb" {
  description = "OS disk size in GiB. Defaults to 250 GiB for the Ludus lab request."
  type        = number
  default     = 250

  validation {
    condition     = var.os_disk_size_gb >= 64
    error_message = "os_disk_size_gb must be at least 64 GiB."
  }
}

variable "os_disk_storage_account_type" {
  description = "Managed disk type for the OS disk. Premium_LRS is Azure Premium SSD."
  type        = string
  default     = "Premium_LRS"

  validation {
    condition     = contains(["Premium_LRS", "Premium_ZRS", "StandardSSD_LRS", "StandardSSD_ZRS"], var.os_disk_storage_account_type)
    error_message = "Use a managed disk type such as Premium_LRS, Premium_ZRS, StandardSSD_LRS, or StandardSSD_ZRS."
  }
}

variable "data_disk_size_gb" {
  description = "Optional extra Premium SSD data disk size in GiB. Set to 0 to disable. For a separate Proxmox/Ludus data disk, set this to 250 or larger."
  type        = number
  default     = 0

  validation {
    condition     = var.data_disk_size_gb == 0 || var.data_disk_size_gb >= 32
    error_message = "data_disk_size_gb must be 0 or at least 32 GiB."
  }
}

variable "data_disk_storage_account_type" {
  description = "Managed disk type for the optional data disk."
  type        = string
  default     = "Premium_LRS"

  validation {
    condition     = contains(["Premium_LRS", "Premium_ZRS", "StandardSSD_LRS", "StandardSSD_ZRS"], var.data_disk_storage_account_type)
    error_message = "Use a managed disk type such as Premium_LRS, Premium_ZRS, StandardSSD_LRS, or StandardSSD_ZRS."
  }
}

variable "image_publisher" {
  description = "Azure Marketplace image publisher."
  type        = string
  default     = "Debian"
}

variable "image_offer" {
  description = "Azure Marketplace image offer."
  type        = string
  default     = "debian-13"
}

variable "image_sku" {
  description = "Azure Marketplace image SKU. If your region rejects 13-gen2, list Debian images and switch to an available Debian 13 SKU."
  type        = string
  default     = "13-gen2"
}

variable "image_version" {
  description = "Azure Marketplace image version."
  type        = string
  default     = "latest"
}

variable "secure_boot_enabled" {
  description = "Keep false for nested virtualization/Proxmox compatibility unless you know your image and VM size support the desired mode."
  type        = bool
  default     = false
}

variable "vtpm_enabled" {
  description = "Keep false for nested virtualization/Proxmox compatibility unless you know your image and VM size support the desired mode."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Additional Azure tags."
  type        = map(string)
  default     = {}
}
