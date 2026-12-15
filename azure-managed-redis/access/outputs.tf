output "object_id" {
  description = "Object id of the identity granted access: the Redis user name the application signs in with"
  value       = azurerm_managed_redis_access_policy_assignment.this.object_id
}
