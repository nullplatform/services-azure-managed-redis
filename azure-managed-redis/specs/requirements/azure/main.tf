################################################################################
# azure-managed-redis service — Azure permissions of the worker
#
# The worker creates, updates and deletes Azure Managed Redis instances
# (Microsoft.Cache/redisEnterprise) and reads their access keys, all inside one
# existing resource group. This module creates a custom role with exactly those
# rights, scoped to that resource group, and assigns it to the worker's identity
# there; plus, when the OpenTofu state lives in Azure, Storage Blob Data
# Contributor on its container, and, for entra_id authentication, Reader on the
# resource group of the application identities. The custom role already covers
# the access policy assignments a link makes on the instance's database. Nothing at subscription level: the service does
# not register resource providers, so Microsoft.Cache must already be registered
# in the subscription.
#
# The caller configures the azurerm provider with an identity that can create
# role definitions and assignments on the resource group (Owner or User Access
# Administrator there).
################################################################################

locals {
  resource_group_name = element(split("/", var.resource_group_id), length(split("/", var.resource_group_id)) - 1)
  role_name           = coalesce(var.role_name, "nullplatform-managed-redis-${local.resource_group_name}")
}

resource "azurerm_role_definition" "managed_redis" {
  name        = local.role_name
  scope       = var.resource_group_id
  description = "nullplatform azure-managed-redis service: manage Azure Managed Redis instances and read their access keys in resource group ${local.resource_group_name}."

  permissions {
    actions = [
      # The deployment module reads the resource group for its default location.
      "Microsoft.Resources/subscriptions/resourceGroups/read",
      # Instances and their default database, including
      # databases/listKeys/action to read the access key handed to links.
      "Microsoft.Cache/redisEnterprise/*",
      # Polling of the long-running create, update and delete operations
      # (operation status and results, read-only).
      "Microsoft.Cache/locations/*/read",
    ]
    not_actions = []
  }

  assignable_scopes = [var.resource_group_id]
}

resource "azurerm_role_assignment" "managed_redis" {
  scope              = var.resource_group_id
  role_definition_id = azurerm_role_definition.managed_redis.role_definition_resource_id
  principal_id       = local.principal_id
  principal_type     = var.principal_type

  depends_on = [terraform_data.identity_choice]
}

resource "azurerm_role_assignment" "tfstate" {
  count = var.tfstate_container_id == null ? 0 : 1

  scope                = var.tfstate_container_id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = local.principal_id
  principal_type       = var.principal_type

  depends_on = [terraform_data.identity_choice]
}

# entra_id authentication: a link reads each managed identity a scope published
# (that it exists, with the published principal id and tags) before granting it access to the instance.
resource "azurerm_role_assignment" "app_identities" {
  count = var.app_identities_resource_group_id == null ? 0 : 1

  scope                = var.app_identities_resource_group_id
  role_definition_name = "Reader"
  principal_id         = local.principal_id
  principal_type       = var.principal_type

  depends_on = [terraform_data.identity_choice]
}
