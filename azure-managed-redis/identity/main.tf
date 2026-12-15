# Read only: the application's managed identity, checked to be the one nullplatform
# created for this application and environment. Run with `tofu plan` and read from
# its planned outputs: it creates nothing and keeps no state.

data "azurerm_user_assigned_identity" "app" {
  name                = var.identity_name
  resource_group_name = var.identity_resource_group_name

  lifecycle {
    # The same check nullplatform/scopes makes before reusing an identity: one
    # with this name that belongs to another application or environment is not used.
    postcondition {
      condition     = try(self.tags["application_id"], "") == var.application_id && try(self.tags["environment"], "") == var.environment
      error_message = "Managed identity ${var.identity_name} does not carry the tags application_id=${var.application_id} and environment=${var.environment}: it was not created by nullplatform for this application and environment."
    }
  }
}

output "principal_id" {
  description = "Object id of the identity"
  value       = data.azurerm_user_assigned_identity.app.principal_id
}
