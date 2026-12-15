mock_provider "azurerm" {
  mock_data "azurerm_user_assigned_identity" {
    defaults = {
      principal_id = "22222222-2222-2222-2222-222222222222"
      tags = {
        application_id = "123"
        environment    = "development"
      }
    }
  }
}

variables {
  subscription_id              = "00000000-0000-0000-0000-000000000000"
  identity_name                = "np-123-development"
  identity_resource_group_name = "rg-app-identities"
  application_id               = "123"
  environment                  = "development"
}

run "reads_the_identity_of_the_application" {
  command = plan
  assert {
    condition     = output.principal_id == "22222222-2222-2222-2222-222222222222"
    error_message = "principal_id: ${output.principal_id}"
  }
  assert {
    condition     = data.azurerm_user_assigned_identity.app.name == "np-123-development" && data.azurerm_user_assigned_identity.app.resource_group_name == "rg-app-identities"
    error_message = "looks up the identity by name in the application identities resource group"
  }
}

run "refuses_an_identity_of_another_application" {
  command = plan
  variables {
    application_id = "456"
  }
  expect_failures = [data.azurerm_user_assigned_identity.app]
}

run "refuses_an_identity_of_another_environment" {
  command = plan
  variables {
    environment = "production"
  }
  expect_failures = [data.azurerm_user_assigned_identity.app]
}
