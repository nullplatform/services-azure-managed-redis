mock_provider "azurerm" {}

variables {
  subscription_id  = "00000000-0000-0000-0000-000000000000"
  managed_redis_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Cache/redisEnterprise/np-cache-0a1b2c3d"
  object_id        = "22222222-2222-2222-2222-222222222222"
}

run "grants_the_object_id" {
  command = apply
  assert {
    condition     = azurerm_managed_redis_access_policy_assignment.this.object_id == "22222222-2222-2222-2222-222222222222" && output.object_id == "22222222-2222-2222-2222-222222222222"
    error_message = "object_id: ${azurerm_managed_redis_access_policy_assignment.this.object_id}"
  }
}

run "refuses_a_value_that_is_not_an_object_id" {
  command = plan
  variables {
    object_id = "not-an-id"
  }
  expect_failures = [var.object_id]
}
