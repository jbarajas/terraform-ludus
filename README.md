# Ludus Lab on Azure with Terraform

This repo creates a single Debian VM in Azure for a new Ludus/Proxmox-style lab host.

Default design:

- Debian 13 VM
- `Standard_D8s_v3` Azure size: 8 vCPU / 32 GiB RAM
- 250 GiB Premium SSD OS disk
- Static Standard public IPv4 address
- SSH key-only login
- Admin username: `aiqlabs`
- Admin ports allowlisted by CIDR:
  - SSH: `22`
  - Proxmox UI: `8006`
- User-facing port allowlist:
  - `8080` by default
- No inbound access from the public internet unless explicitly allowlisted

## Important static IP behavior

The public IP is created as a **Static** Azure Public IP resource. It remains dedicated to this lab while the Public IP resource exists and stays assigned.

Use:

```bash
make stop
make start
```

to spin the VM down/up without deleting the static public IP.

`make stop` runs `az vm deallocate`. That means:

| Resource | After `make stop` | Notes |
| --- | --- | --- |
| VM compute | Stopped/deallocated | Compute billing stops. |
| Azure VM resource | Kept | The VM object still exists. |
| OS disk | Kept | Still billable as managed disk storage. |
| Optional data disk | Kept | Still billable as managed disk storage. |
| NIC / NSG / VNet | Kept | Network configuration remains in place. |
| Static Public IP resource | **Kept** | The same IP is reused by `make start`. |

Verify the Public IP resource at any time:

```bash
make ip
make public-ip-info
```

Do **not** use `make destroy` unless you are okay with Terraform deleting the Public IP resource and releasing the address. `destroy` is intentionally separate from `stop`.

## Prerequisites

Install these locally:

- Azure CLI
- Terraform >= 1.6
- GNU Make
- SSH client

Authenticate to Azure:

```bash
az login
az account list --output table
az account set --subscription "<SUBSCRIPTION_ID>"
export ARM_SUBSCRIPTION_ID="<SUBSCRIPTION_ID>"
```

AzureRM provider v4 requires a subscription ID during `plan` and `apply`. You can either export `ARM_SUBSCRIPTION_ID` or set `subscription_id` in `terraform/terraform.tfvars`.

## Configure the lab

Copy the example variables file:

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

Edit `terraform/terraform.tfvars`.

### SSH keys

Paste one or more **public** SSH keys:

```hcl
ssh_public_keys = [
  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAA... alice@laptop",
  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5BBBB... bob@workstation",
]
```

Never paste private keys into Terraform files.

### Admin IP allowlist

Use CIDR notation. For one IPv4 address, use `/32`:

```hcl
admin_source_cidrs = [
  "203.0.113.10/32",
]
```

These CIDRs can reach:

- `22/tcp` for SSH
- `8006/tcp` for Proxmox

The Terraform validation intentionally rejects `0.0.0.0/0` and `::/0` for the allowlists.

### User IP allowlist for 8080

Users who should reach the service on port 8080 go here:

```hcl
user_8080_source_cidrs = [
  "198.51.100.25/32",
  "198.51.100.26/32",
]
```

The default user-facing ports are:

```hcl
user_ports = [8080]
```

To expose another user-facing TCP port later, add it to `user_ports` and run `make apply`:

```hcl
user_ports = [8080, 8443]
```

Keep admin-only ports in `admin_ports`:

```hcl
admin_ports = [22, 8006]
```

## Deploy

From the repo root:

```bash
make init
make plan
make apply
```

Show the static public IP:

```bash
make ip
```

SSH into the VM:

```bash
make ssh
```

Or manually:

```bash
ssh aiqlabs@$(terraform -chdir=terraform output -raw public_ip_address)
```

## Spin down and spin up

Stop/deallocate the VM without deleting Terraform-managed infrastructure:

```bash
make stop
```

`make stop` is the safe daily shutdown command. It deallocates the VM so you are not paying for running compute, but it does **not** delete the static Public IP resource, disks, NIC, NSG, VNet, or resource group.

Start it again:

```bash
make start
```

Check status and confirm the IP:

```bash
make status
make ip
make public-ip-info
```

The IP should remain the same across `make stop` / `make start`.

## Snapshot the OS disk

Create an incremental OS disk snapshot:

```bash
make snapshot-os
```

List snapshots in the resource group:

```bash
make snapshots
```

This is a simple snapshot workflow. For long-term retention, policy-based restore, or compliance backup, add Azure Backup / Recovery Services Vault as a second phase.

## Validate nested virtualization

After SSHing in:

```bash
sudo check-nested-virt
```

You want to see either `vmx` or `svm` CPU flags and ideally `/dev/kvm`.

## Debian image notes

Defaults:

```hcl
image_publisher = "Debian"
image_offer     = "debian-13"
image_sku       = "13-gen2"
image_version   = "latest"
```

If your region rejects the image SKU, list available Debian 13 images:

```bash
az vm image list \
  --publisher Debian \
  --offer debian-13 \
  --all \
  --location eastus \
  --output table
```

Then update `image_sku` in `terraform.tfvars`.

## Disk layout

Default is a single 250 GiB Premium SSD OS disk:

```hcl
os_disk_size_gb              = 250
os_disk_storage_account_type = "Premium_LRS"
```

Optional separate data disk:

```hcl
data_disk_size_gb              = 250
data_disk_storage_account_type = "Premium_LRS"
```

If you enable the data disk, the VM will receive an additional empty managed disk. You still need to partition, format, mount, and add it to `/etc/fstab` inside Debian.

## Proxmox and Ludus notes

This Terraform creates the Azure host and network guardrails. It does not install Proxmox or Ludus automatically.

Suggested next steps inside the VM:

1. Verify nested virtualization with `sudo check-nested-virt`.
2. Install Proxmox or Ludus following your chosen install procedure.
3. Keep Proxmox web UI on port `8006` restricted to `admin_source_cidrs`.
4. Use NAT/routing for nested guests rather than expecting Azure to bridge arbitrary nested VM MAC addresses directly onto the VNet.
5. Add only intentional user-facing ports to `user_ports`.

## Common commands

```bash
make help          # Show targets
make fmt           # Format Terraform
make validate      # Validate Terraform
make plan          # Preview changes
make apply         # Apply changes
make output        # Show Terraform outputs
make ip            # Print public IP
make public-ip-info # Show Azure Public IP resource details
make ssh           # SSH as the Terraform admin user
make stop          # Deallocate VM, preserving disks and static IP resource
make start         # Start VM
make down          # Alias for make stop
make up            # Alias for make start
make status        # Show VM power state
make snapshot-os   # Create incremental OS disk snapshot
make snapshots     # List snapshots in the resource group
make destroy       # Delete Terraform-managed resources, including public IP
```

## Troubleshooting

### VM size unavailable or quota exceeded

Check available sizes and quota in your region:

```bash
az vm list-sizes --location eastus --output table | grep Standard_D8s_v3
az vm list-usage --location eastus --output table
```

You may need to request vCPU quota for the Dsv3 family or choose another region.

### SSH blocked

Confirm your current public IP and update `admin_source_cidrs`:

```bash
curl -4 https://ifconfig.me
```

Then run:

```bash
make apply
```

### Port 8080 blocked

Confirm the user's public IP is in `user_8080_source_cidrs`, then run:

```bash
make apply
```

### Terraform asks for subscription ID

Set it explicitly:

```bash
export ARM_SUBSCRIPTION_ID="<SUBSCRIPTION_ID>"
```

or edit:

```hcl
subscription_id = "<SUBSCRIPTION_ID>"
```

in `terraform/terraform.tfvars`.
