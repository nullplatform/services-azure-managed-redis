variable "subscription_id" {
  description = "Azure subscription of the managed identity, from its published resource id"
  type        = string
}

variable "identity_name" {
  description = "Name of the managed identity, from its published resource id"
  type        = string
}

variable "identity_resource_group_name" {
  description = "Resource group of the managed identity, from its published resource id"
  type        = string
}

variable "principal_id" {
  description = "Object id the scope published for the identity; Azure's must be the same"
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F-]{36}$", var.principal_id))
    error_message = "principal_id must be an object id (a UUID)."
  }
}
