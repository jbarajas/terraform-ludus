SHELL := /usr/bin/env bash
.DEFAULT_GOAL := help

TF_DIR ?= terraform
TFVARS ?= terraform.tfvars
TFVARS_ARG := $(if $(wildcard $(TF_DIR)/$(TFVARS)),-var-file=$(TFVARS),)

.PHONY: help init fmt validate plan apply destroy output ip public-ip-info ssh start stop up down restart status snapshot-os snapshots check-tools

help: ## Show this help
	@awk 'BEGIN {FS = ":.*##"; print "Available targets:"} /^[a-zA-Z0-9_.-]+:.*##/ {printf "  %-14s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

check-tools: ## Verify required local tools are installed
	@command -v terraform >/dev/null || { echo "terraform is required"; exit 1; }
	@command -v az >/dev/null || { echo "Azure CLI az is required"; exit 1; }
	@command -v ssh >/dev/null || { echo "ssh is required"; exit 1; }

init: check-tools ## Initialize Terraform
	terraform -chdir=$(TF_DIR) init

fmt: ## Format Terraform files
	terraform -chdir=$(TF_DIR) fmt -recursive

validate: fmt ## Validate Terraform configuration
	terraform -chdir=$(TF_DIR) validate

plan: check-tools fmt ## Preview Terraform changes
	terraform -chdir=$(TF_DIR) plan $(TFVARS_ARG)

apply: check-tools fmt ## Apply Terraform changes
	terraform -chdir=$(TF_DIR) apply $(TFVARS_ARG)

output: ## Show Terraform outputs
	terraform -chdir=$(TF_DIR) output

ip: ## Print the static public IP address
	@terraform -chdir=$(TF_DIR) output -raw public_ip_address

public-ip-info: check-tools ## Show the Azure Public IP resource that make stop preserves
	@rg="$$(terraform -chdir=$(TF_DIR) output -raw resource_group_name)"; \
	pip="$$(terraform -chdir=$(TF_DIR) output -raw public_ip_name)"; \
	az network public-ip show --resource-group "$$rg" --name "$$pip" --query "{name:name, ip:ipAddress, allocation:publicIPAllocationMethod, sku:sku.name, provisioningState:provisioningState}" --output table

ssh: ## SSH to the VM as the Terraform admin user
	@ip="$$(terraform -chdir=$(TF_DIR) output -raw public_ip_address)"; \
	user="$$(terraform -chdir=$(TF_DIR) output -raw admin_username)"; \
	echo "ssh $$user@$$ip"; \
	ssh "$$user@$$ip"

start: check-tools ## Start the Azure VM and reuse the existing static Public IP
	@rg="$$(terraform -chdir=$(TF_DIR) output -raw resource_group_name)"; \
	vm="$$(terraform -chdir=$(TF_DIR) output -raw vm_name)"; \
	ip="$$(terraform -chdir=$(TF_DIR) output -raw public_ip_address)"; \
	echo "Starting VM $$vm. Static Public IP resource will be reused: $$ip"; \
	az vm start --resource-group "$$rg" --name "$$vm" --output table

stop: check-tools ## Deallocate VM; preserve VM resource, disks, NIC, NSG, and static Public IP
	@rg="$$(terraform -chdir=$(TF_DIR) output -raw resource_group_name)"; \
	vm="$$(terraform -chdir=$(TF_DIR) output -raw vm_name)"; \
	ip="$$(terraform -chdir=$(TF_DIR) output -raw public_ip_address)"; \
	echo "Deallocating VM $$vm to stop compute billing."; \
	echo "This does NOT delete Terraform resources; disks, NIC, NSG, and static Public IP remain: $$ip"; \
	az vm deallocate --resource-group "$$rg" --name "$$vm" --output table

up: start ## Alias for start; starts the existing VM with the existing static Public IP

down: stop ## Alias for stop; deallocates VM without deleting the static Public IP

restart: stop start ## Deallocate then start the VM; static Public IP is preserved

status: check-tools ## Show VM power state
	@rg="$$(terraform -chdir=$(TF_DIR) output -raw resource_group_name)"; \
	vm="$$(terraform -chdir=$(TF_DIR) output -raw vm_name)"; \
	az vm get-instance-view --resource-group "$$rg" --name "$$vm" --query "instanceView.statuses[].displayStatus" --output table

snapshot-os: check-tools ## Create an incremental snapshot of the current OS disk
	@rg="$$(terraform -chdir=$(TF_DIR) output -raw resource_group_name)"; \
	vm="$$(terraform -chdir=$(TF_DIR) output -raw vm_name)"; \
	disk_id="$$(az vm show --resource-group "$$rg" --name "$$vm" --query "storageProfile.osDisk.managedDisk.id" --output tsv)"; \
	snap_name="$${vm}-os-$$(date -u +%Y%m%d%H%M%S)"; \
	echo "Creating snapshot $$snap_name from $$disk_id"; \
	az snapshot create --resource-group "$$rg" --name "$$snap_name" --source "$$disk_id" --incremental true --sku Premium_LRS --tags purpose=ludus-lab created_by=make --output table

snapshots: check-tools ## List snapshots in the Terraform resource group
	@rg="$$(terraform -chdir=$(TF_DIR) output -raw resource_group_name)"; \
	az snapshot list --resource-group "$$rg" --query "[].{name:name,time:timeCreated,incremental:incremental,sku:sku.name}" --output table

destroy: check-tools ## Destroy Terraform-managed resources, including releasing the static Public IP
	@echo "WARNING: this deletes Terraform-managed resources, including the static Public IP resource."; \
	echo "Use 'make stop' instead when you only want to deallocate the VM and keep the IP."; \
	read -r -p "Type 'destroy' to continue: " confirm; \
	if [[ "$$confirm" != "destroy" ]]; then echo "Cancelled"; exit 1; fi
	terraform -chdir=$(TF_DIR) destroy $(TFVARS_ARG)
