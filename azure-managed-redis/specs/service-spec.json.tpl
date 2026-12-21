{
  "name": "Azure Managed Redis",
  "slug": "azure-managed-redis",
  "type": "dependency",
  "unique": false,
  "assignable_to": "any",
  "use_default_actions": true,
  "available_actions": [],
  "available_links": ["connect"],
  "selectors": {
    "category": "Database",
    "imported": false,
    "provider": "Azure",
    "sub_category": "Cache"
  },
  "attributes": {
    "schema": {
      "type": "object",
      "$schema": "http://json-schema.org/draft-07/schema#",
      "required": ["sku_name"],
      "properties": {
        "sku_name": {
          "type": "string",
          "title": "Size",
          "description": "Balanced tier SKU (memory to vCPU 4:1); the number grows with the memory. B0 and B1 are the entry sizes. Can be raised after creation; a smaller size is refused when Azure would have to recreate the instance",
          "enum": ["Balanced_B0", "Balanced_B1", "Balanced_B3", "Balanced_B5"],
          "default": "Balanced_B0",
          "editableOn": ["create", "update"],
          "visibleOn": ["create", "update", "read"],
          "order": 1
        },
        "eviction_policy": {
          "type": "string",
          "title": "Eviction policy",
          "description": "What Redis evicts when its memory is full (maxmemory-policy). Volatile policies only evict keys with a TTL; NoEviction rejects writes instead",
          "enum": ["VolatileLRU", "VolatileLFU", "VolatileTTL", "VolatileRandom", "AllKeysLRU", "AllKeysLFU", "AllKeysRandom", "NoEviction"],
          "default": "VolatileLRU",
          "editableOn": ["create", "update"],
          "visibleOn": ["create", "update", "read"],
          "order": 2
        },
        "high_availability_enabled": {
          "type": "boolean",
          "title": "High availability",
          "description": "Replicate the data across nodes. Turning it off lowers the cost, for development only. Fixed after creation",
          "default": true,
          "editableOn": ["create"],
          "visibleOn": ["create", "read"],
          "order": 3
        },
        "clustering_policy": {
          "type": "string",
          "title": "Clustering policy",
          "description": "EnterpriseCluster exposes a single endpoint any Redis client can use. OSSCluster needs a cluster-aware client. Fixed after creation",
          "enum": ["EnterpriseCluster", "OSSCluster"],
          "default": "EnterpriseCluster",
          "editableOn": ["create"],
          "visibleOn": ["create", "read"],
          "order": 4
        },
        "redis_name": {
          "type": "string",
          "title": "Instance name",
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 5
        },
        "redis_host": {
          "type": "string",
          "title": "Host",
          "description": "Public endpoint (<name>.<region>.redis.azure.net), TLS only",
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 6
        },
        "redis_port": {
          "type": "number",
          "title": "Port",
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 7
        },
        "resource_group": {
          "type": "string",
          "title": "Resource group",
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 8
        },
        "location": {
          "type": "string",
          "title": "Region",
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 9
        },
        "redis_access_key": {
          "type": "string",
          "title": "Access key",
          "description": "Primary access key of the instance, handed to every linked application",
          "secret": true,
          "visibleOn": [],
          "editableOn": []
        }
      }
    },
    "values": {
      "sku_name": "Balanced_B0",
      "eviction_policy": "VolatileLRU",
      "high_availability_enabled": true,
      "clustering_policy": "EnterpriseCluster"
    }
  }
}
