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
        "authentication": {
          "type": "string",
          "title": "Authentication",
          "description": "How the application signs in. access_key: it gets the instance's access key, shared by every access_key link. entra_id: it signs in as its own managed identity (its scopes need IAM.MODE azure) and gets no secret. Fixed after linking",
          "enum": ["access_key", "entra_id"],
          "default": "access_key",
          "editableOn": ["create"],
          "visibleOn": ["create", "read"],
          "order": 0
        },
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
        "redis_auth_mode": {
          "type": "string",
          "title": "Authentication",
          "description": "The link's authentication, for the application: access_key (the password is <SERVICE_SLUG>_REDIS_AUTH) or entra_id (sign in as the application's managed identity, user <SERVICE_SLUG>_REDIS_USER, with an Entra ID token). Exported as <SERVICE_SLUG>_REDIS_AUTH_MODE",
          "export": true,
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 4
        },
        "redis_user": {
          "type": "string",
          "title": "Redis user",
          "description": "With entra_id authentication: the object id of the application's managed identity, the user it signs in as. Exported as <SERVICE_SLUG>_REDIS_USER",
          "export": true,
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 5
        },
        "redis_identity": {
          "type": "string",
          "title": "Managed identity",
          "description": "With entra_id authentication: the managed identity granted access, np-<application id>-<environment>",
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 6
        },
        "redis_auth": {
          "type": "string",
          "title": "Access key",
          "description": "With access_key authentication: the access key of the instance, shared by every linked application, exported as the secret <SERVICE_SLUG>_REDIS_AUTH",
          "export": {"type": "environment_variable", "secret": true},
          "secret": true,
          "visibleOn": [],
          "editableOn": [],
          "order": 7
        }
      }
    },
    "values": {}
  }
}
