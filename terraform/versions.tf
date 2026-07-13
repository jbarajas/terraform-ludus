terraform {
  required_version = ">= 1.6.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}

  # AzureRM provider v4 requires the subscription ID for plan/apply.
  # You can set this variable in terraform.tfvars or export ARM_SUBSCRIPTION_ID.
  subscription_id = var.subscription_id
}
