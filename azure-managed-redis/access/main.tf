# Entra ID access of one application identity to the service's instance: an
# access policy assignment of the "default" policy (data access) on the default
# database. Azure keys the assignment by the identity's object id, so this state
# is per identity, not per link: links of the same application and environment
# share it. The object id always comes from the identity module, which reads it
# from Azure and checks the identity's tags.

resource "azurerm_managed_redis_access_policy_assignment" "this" {
  managed_redis_id = var.managed_redis_id
  object_id        = var.object_id
}
