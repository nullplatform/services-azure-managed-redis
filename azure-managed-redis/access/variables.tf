variable "subscription_id" {
  description = "Azure subscription of the instance"
  type        = string
}

variable "managed_redis_id" {
  description = "Resource id of the service's Azure Managed Redis instance"
  type        = string
}

variable "object_id" {
  description = "Object id of the application's managed identity, as the identity module read it from Azure"
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F-]{36}$", var.object_id))
    error_message = "object_id must be an object id (a UUID)."
  }
}
