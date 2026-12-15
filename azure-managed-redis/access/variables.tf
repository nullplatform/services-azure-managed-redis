variable "subscription_id" {
  description = "Azure subscription of the instance and of the application's managed identity"
  type        = string
}

variable "managed_redis_id" {
  description = "Resource id of the service's Azure Managed Redis instance"
  type        = string
}

variable "identity_name" {
  description = "Managed identity of the application in the environment: np-<application id>-<environment>, as nullplatform/scopes names it with IAM.MODE azure"
  type        = string
}

variable "identity_resource_group_name" {
  description = "Resource group of the application managed identities (IAM.AZURE.RESOURCE_GROUP of the scopes)"
  type        = string
}

variable "application_id" {
  description = "Linking application: the identity must carry it in its application_id tag"
  type        = string
}

variable "environment" {
  description = "Environment of the link, lowercased: the identity must carry it in its environment tag"
  type        = string
}

variable "object_id" {
  description = "Principal id of the identity. Null on apply (read from the identity); set on destroy, so a deleted identity does not block the revoke"
  type        = string
  default     = null
}
