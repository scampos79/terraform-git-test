terraform {
  backend "azurerm" {
    resource_group_name  = "rg-terraform-state"
    storage_account_name = "stterraformsebalab"
    container_name       = "tfstate"
    key                  = "terraform-git-test.terraform.tfstate"

    use_azuread_auth = true
    use_cli          = true
  }
}
