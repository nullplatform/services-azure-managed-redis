{
  "name": "Connect",
  "slug": "connect",
  "unique": true,
  "assignable_to": "any",
  "use_default_actions": true,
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
      "required": [],
      "properties": {
        "redis_host": {
          "type": "string",
          "title": "Host",
          "description": "Endpoint of the Redis instance, exported as <SERVICE_SLUG>_REDIS_HOST",
          "export": true,
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 1
        },
        "redis_port": {
          "type": "string",
          "title": "Port",
          "description": "Redis port, exported as <SERVICE_SLUG>_REDIS_PORT",
          "export": true,
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 2
        },
        "redis_tls": {
          "type": "string",
          "title": "TLS",
          "description": "Always true: the instance only accepts TLS connections. Exported as <SERVICE_SLUG>_REDIS_TLS",
          "export": true,
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 3
        },
        "redis_auth": {
          "type": "string",
          "title": "Access key",
          "description": "Access key of the instance, shared by every linked application, exported as the secret <SERVICE_SLUG>_REDIS_AUTH",
          "export": {"type": "environment_variable", "secret": true},
          "secret": true,
          "visibleOn": [],
          "editableOn": [],
          "order": 4
        }
      }
    },
    "values": {}
  }
}
