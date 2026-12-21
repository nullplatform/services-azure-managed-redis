# The resource group is a prerequisite: this module only reads it. Each service
# instance owns one Azure Managed Redis cluster inside it.
data "azurerm_resource_group" "this" {
  name = var.resource_group_name
}

resource "azurerm_managed_redis" "this" {
  name                = var.name
  resource_group_name = data.azurerm_resource_group.this.name
  location            = coalesce(var.location, data.azurerm_resource_group.this.location)
  sku_name            = var.sku_name

  high_availability_enabled = var.high_availability_enabled
  # Public endpoint: TLS and the access key protect it.
  public_network_access = "Enabled"

  default_database {
    # Off by default in Managed Redis (Entra ID only); the service hands the
    # primary key to every linked application.
    access_keys_authentication_enabled = true
    # TLS only. Managed Redis has no minimum TLS version setting.
    client_protocol   = "Encrypted"
    clustering_policy = var.clustering_policy
    eviction_policy   = var.eviction_policy
  }

  tags = {
    "managed-by" = "nullplatform"
    "service-id" = var.service_id
  }
}
