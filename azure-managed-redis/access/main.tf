# Entra ID access of one scope identity to the service's instance: an access
# policy assignment of the "default" policy (data access) on the default
# database. Azure keys the assignment by the identity's object id, so this state
# is per identity, not per link: links that cover the same identity share it.
# The object id is the one a scope published, checked in Azure by the identity
# module before it is granted.

resource "azurerm_managed_redis_access_policy_assignment" "this" {
  managed_redis_id = var.managed_redis_id
  object_id        = var.object_id
}
