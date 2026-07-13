# AGENTS.md - Cursor / AI Agent Instructions

This repository provisions a single Debian Azure VM for a new Ludus lab. Treat it as security-sensitive infrastructure code.

## Non-negotiable requirements

- Keep SSH authentication key-only. Do not add password authentication.
- Never commit private keys, credentials, Azure tokens, `.env` files, or real `terraform.tfvars` files.
- Keep the default admin username as `aiqlabs` unless the user explicitly asks to change it.
- Keep the default VM size as `Standard_D8s_v3` unless the user explicitly asks to change it.
- Keep the default OS disk at 250 GiB and Premium SSD (`Premium_LRS`) unless the user explicitly asks to change it.
- Preserve the separation between admin and user access:
  - Admin CIDRs: SSH `22/tcp` and Proxmox `8006/tcp`
  - User CIDRs: `8080/tcp` by default, plus only explicitly requested user-facing ports
- Do not open admin ports to `0.0.0.0/0` or `::/0`.
- Do not weaken the CIDR validation that blocks wide-open access.
- Do not add an unsupported `security_type` argument to `azurerm_linux_virtual_machine`. For nested virtualization compatibility, this repo uses `secure_boot_enabled = false` and `vtpm_enabled = false` by default.

## Static IP operational model

The static public IP remains stable only while the Azure Public IP resource exists and remains assigned. The intended lifecycle is:

- Create/update infrastructure with Terraform.
- Stop the VM with `make stop` / `az vm deallocate` when not in use.
- `make stop` must never run `terraform destroy` and must not delete the VM, disks, NIC, NSG, VNet, resource group, or Public IP resource.
- Start the VM with `make start`.
- Use `make public-ip-info` or `make ip` to confirm the retained address.
- Avoid `make destroy` unless the user accepts losing the public IP resource.

If the user asks for an IP that survives full Terraform destroy/recreate, split the public IP into a separate Terraform state or manually pre-create/import the Public IP resource. Do not pretend a destroyed Public IP resource keeps its address.

## Terraform style

- Run `make fmt` after modifying `.tf` files.
- Prefer variables over hard-coded access lists or ports.
- Keep `terraform.tfvars.example` realistic but use documentation IP ranges only (`203.0.113.0/24`, `198.51.100.0/24`, `192.0.2.0/24`) and fake SSH keys.
- Keep outputs useful for Makefile automation: `resource_group_name`, `vm_name`, `admin_username`, `public_ip_address`, `public_ip_name`, `public_ip_id`.
- Use AzureRM provider v4 syntax. In particular, network interface booleans are `accelerated_networking_enabled` and `ip_forwarding_enabled`.

## Security review checklist

Before finalizing changes, verify:

1. No private material is committed.
2. Admin ports are allowlisted only by `admin_source_cidrs`.
3. User-facing ports are allowlisted only by `user_8080_source_cidrs`.
4. NSG default deny is not bypassed by broad allow rules.
5. SSH password auth is disabled.
6. Public IP is Standard + Static.
7. Disk type remains SSD by default.
8. README and `terraform.tfvars.example` stay in sync with variables.

## Ludus / Proxmox notes

This repo creates the Azure host. It does not install Proxmox or Ludus. If asked to add installation automation:

- Put install scripts under `scripts/` and keep them idempotent.
- Do not embed passwords or API tokens.
- Keep Proxmox `8006/tcp` admin-only.
- Include a rollback/snapshot note before major install steps.
- Prefer NAT/routed nested guest networking on Azure. Do not assume arbitrary nested VM MAC bridging will work like bare metal.
