output "id" {
  description = "Azure resource id of the instance"
  value       = azurerm_managed_redis.this.id
}

output "hostname" {
  description = "Hostname of the instance (<name>.<region>.redis.azure.net)"
  value       = azurerm_managed_redis.this.hostname
}

output "port" {
  description = "Port of the default database"
  value       = azurerm_managed_redis.this.default_database[0].port
}

output "location" {
  description = "Region of the instance"
  value       = azurerm_managed_redis.this.location
}

output "primary_access_key" {
  description = "Primary access key of the default database"
  value       = azurerm_managed_redis.this.default_database[0].primary_access_key
  sensitive   = true
}
