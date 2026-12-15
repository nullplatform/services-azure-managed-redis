variable "subscription_id" {
  description = "Azure subscription of the application's managed identity"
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
  description = "The identity must carry it in its application_id tag"
  type        = string
}

variable "environment" {
  description = "Lowercased; the identity must carry it in its environment tag"
  type        = string
}
