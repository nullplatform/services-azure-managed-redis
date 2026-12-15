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
  managed_redis_id             = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Cache/redisEnterprise/np-cache-0a1b2c3d"
  identity_name                = "np-123-development"
  identity_resource_group_name = "rg-app-identities"
  application_id               = "123"
  environment                  = "development"
}

run "grants_the_identity_of_the_application" {
  command = apply
  assert {
    condition     = azurerm_managed_redis_access_policy_assignment.this.object_id == "22222222-2222-2222-2222-222222222222" && output.object_id == "22222222-2222-2222-2222-222222222222"
    error_message = "object_id: ${azurerm_managed_redis_access_policy_assignment.this.object_id}"
  }
  assert {
    condition     = data.azurerm_user_assigned_identity.app[0].name == "np-123-development" && data.azurerm_user_assigned_identity.app[0].resource_group_name == "rg-app-identities"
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

run "known_object_id_skips_the_lookup" {
  command = apply
  variables {
    object_id = "55555555-5555-5555-5555-555555555555"
  }
  assert {
    condition     = length(data.azurerm_user_assigned_identity.app) == 0 && output.object_id == "55555555-5555-5555-5555-555555555555"
    error_message = "with object_id set, the identity is not read"
  }
}
