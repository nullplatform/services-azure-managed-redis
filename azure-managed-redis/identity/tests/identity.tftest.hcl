mock_provider "azurerm" {
  mock_data "azurerm_user_assigned_identity" {
    defaults = {
      principal_id = "aaaaaaaa-2222-2222-2222-222222222222"
    }
  }
}

variables {
  subscription_id              = "00000000-0000-0000-0000-000000000000"
  identity_name                = "example-identity"
  identity_resource_group_name = "rg-example"
  principal_id                 = "aaaaaaaa-2222-2222-2222-222222222222"
}

run "reads_the_published_identity" {
  command = plan
  assert {
    condition     = output.principal_id == "aaaaaaaa-2222-2222-2222-222222222222"
    error_message = "principal_id: ${output.principal_id}"
  }
  assert {
    condition     = data.azurerm_user_assigned_identity.this.name == "example-identity" && data.azurerm_user_assigned_identity.this.resource_group_name == "rg-example"
    error_message = "looks up the identity by the name and resource group of its resource id"
  }
}

run "compares_the_principal_id_case_insensitively" {
  command = plan
  variables {
    principal_id = "AAAAAAAA-2222-2222-2222-222222222222"
  }
  assert {
    condition     = output.principal_id == "aaaaaaaa-2222-2222-2222-222222222222"
    error_message = "principal_id: ${output.principal_id}"
  }
}

run "refuses_an_identity_with_another_principal_id" {
  command = plan
  variables {
    principal_id = "33333333-3333-3333-3333-333333333333"
  }
  expect_failures = [data.azurerm_user_assigned_identity.this]
}

run "refuses_a_value_that_is_not_an_object_id" {
  command = plan
  variables {
    principal_id = "not-an-id"
  }
  expect_failures = [var.principal_id]
}
