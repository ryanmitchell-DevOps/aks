###############################################################################
# Remote state backend.
#
# Fill in storage_account_name with the value produced by `bootstrap`, then run:
#   terraform init
###############################################################################
terraform {
  backend "azurerm" {
    resource_group_name  = "tfstate-rg"
    storage_account_name = "tfstateCHANGEME" # <-- from bootstrap output
    container_name       = "tfstate"
    key                  = "aks/prod.tfstate"
    use_azuread_auth     = true
  }
}
