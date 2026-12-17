# Read only: a managed identity a scope published in its scope_identity, checked to
# exist and to be the identity the scope said it is. Run with `tofu plan` and read from
# its planned outputs: it creates nothing and keeps no state.
#
# Nothing here knows how scopes name their identities or which tags they carry: the
# name and resource group come from the resource id the scope published.

data "azurerm_user_assigned_identity" "this" {
  name                = var.identity_name
  resource_group_name = var.identity_resource_group_name

  lifecycle {
    # The identity at that resource id must be the one the scope published: an identity
    # deleted and created again under the same name has another principal id.
    postcondition {
      condition     = lower(self.principal_id) == lower(var.principal_id)
      error_message = "Managed identity ${var.identity_name} in ${var.identity_resource_group_name} has principal id ${self.principal_id}, not the published ${var.principal_id}."
    }
  }
}

output "principal_id" {
  description = "Object id of the identity, as Azure holds it"
  value       = data.azurerm_user_assigned_identity.this.principal_id
}
