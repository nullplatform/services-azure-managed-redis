variable "subscription_id" {
  description = "Azure subscription of the resource group"
  type        = string
}

variable "resource_group_name" {
  description = "Existing resource group the Redis instance is created in"
  type        = string
}

variable "location" {
  description = "Azure region (short name, e.g. eastus2); null uses the resource group's"
  type        = string
  default     = null
}

variable "service_id" {
  description = "nullplatform service id, tagged on the instance"
  type        = string
}

variable "name" {
  description = "Name of the instance. Fixed for the life of the service: it is part of the hostname"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]([a-z0-9-]{0,58}[a-z0-9])?$", var.name)) && !strcontains(var.name, "--")
    error_message = "name must be 1-60 lowercase letters, digits and single hyphens, starting and ending with a letter or digit."
  }
}

variable "sku_name" {
  description = "Balanced tier SKU: the size is in the name"
  type        = string
  default     = "Balanced_B0"

  validation {
    condition     = contains(["Balanced_B0", "Balanced_B1", "Balanced_B3", "Balanced_B5"], var.sku_name)
    error_message = "sku_name must be Balanced_B0, Balanced_B1, Balanced_B3 or Balanced_B5."
  }
}

variable "high_availability_enabled" {
  description = "Replicate across nodes. Fixed at creation: changing it recreates the instance"
  type        = bool
  default     = true
}

variable "clustering_policy" {
  description = "EnterpriseCluster (a single endpoint, any Redis client) or OSSCluster (needs a cluster-aware client). Fixed at creation"
  type        = string
  default     = "EnterpriseCluster"

  validation {
    condition     = contains(["EnterpriseCluster", "OSSCluster"], var.clustering_policy)
    error_message = "clustering_policy must be EnterpriseCluster or OSSCluster."
  }
}

variable "eviction_policy" {
  description = "What Redis evicts when the memory is full (maxmemory-policy)"
  type        = string
  default     = "VolatileLRU"

  validation {
    condition     = contains(["AllKeysLFU", "AllKeysLRU", "AllKeysRandom", "VolatileLRU", "VolatileLFU", "VolatileTTL", "VolatileRandom", "NoEviction"], var.eviction_policy)
    error_message = "eviction_policy must be one of AllKeysLFU, AllKeysLRU, AllKeysRandom, VolatileLRU, VolatileLFU, VolatileTTL, VolatileRandom, NoEviction."
  }
}
