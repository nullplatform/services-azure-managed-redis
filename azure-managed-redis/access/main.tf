# Entra ID access of one application identity to the service's instance: an
# access policy assignment of the "default" policy (data access) on the default
# database. Azure keys the assignment by the identity's object id, so this state
# is per identity, not per link: links of the same application and environment
# share it.

data "azurerm_user_assigned_identity" "app" {
  count = var.object_id == null ? 1 : 0

  name                = var.identity_name
  resource_group_name = var.identity_resource_group_name

  lifecycle {
    # The same check nullplatform/scopes makes before reusing an identity: one
    # with this name that belongs to another application or environment is not
    # granted anything.
    postcondition {
      condition     = try(self.tags["application_id"], "") == var.application_id && try(self.tags["environment"], "") == var.environment
      error_message = "Managed identity ${var.identity_name} does not carry the tags application_id=${var.application_id} and environment=${var.environment}: it was not created by nullplatform for this application and environment."
    }
  }
}

locals {
  object_id = var.object_id != null ? var.object_id : data.azurerm_user_assigned_identity.app[0].principal_id
}

resource "azurerm_managed_redis_access_policy_assignment" "this" {
  managed_redis_id = var.managed_redis_id
  object_id        = local.object_id
}
