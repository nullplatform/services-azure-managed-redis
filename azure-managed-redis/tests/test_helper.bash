# Shared by the bats tests: a copy of the service under BATS_TEST_TMPDIR, with np and tofu
# stubbed. np answers from JSON files in $FIXTURES; tofu records the grants (apply) and
# revokes (destroy) of the access module in $FIXTURES/tofu.log, and fails the identity
# lookup of <name> when $FIXTURES/missing-<name>, $FIXTURES/mismatch-<name> (another principal)
# or $FIXTURES/foreign-<name> (tags of another application or scope) exists.

helper_setup() {
  export SERVICE_PATH="$BATS_TEST_TMPDIR/service"
  export FIXTURES="$BATS_TEST_TMPDIR/fixtures"
  local src="$BATS_TEST_DIRNAME/.."
  mkdir -p "$SERVICE_PATH" "$FIXTURES" "$BATS_TEST_TMPDIR/bin"
  cp -R "$src/scripts" "$src/identity" "$src/access" "$src/values.yaml" "$SERVICE_PATH/"
  rm -rf "$SERVICE_PATH/identity/.terraform" "$SERVICE_PATH/access/.terraform"

  cat >"$BATS_TEST_TMPDIR/bin/np" <<'STUB'
#!/bin/bash
args="$*" id="" body="" results="" link_action=""
while [ $# -gt 0 ]; do
  case "$1" in
    --id) id="$2"; shift ;;
    --body) body="$2"; shift ;;
    --results) results="$2"; shift ;;
    --link-action-id) link_action="$2"; shift ;;
  esac
  shift
done
answer() { [ -f "$FIXTURES/$1" ] && cat "$FIXTURES/$1" || { echo "not found: $1" >&2; exit 1; }; }
case "$args" in
  "link read"*) answer link.json ;;
  "link list"*) answer links.json ;;
  "link patch"*) printf '%s' "$body" >"$FIXTURES/patch.json" ;;
  "link action update"*)
    printf '%s' "$link_action" >"$FIXTURES/action-id"
    printf '%s' "$results" >"$FIXTURES/results.json" ;;
  "scope read"*) answer "scope-$id.json" ;;
  "scope list"*) answer scopes.json ;;
  "service read"*) if [ "$id" = "svc-1" ]; then answer service-redis.json; else answer "service-$id.json"; fi ;;
  "service list"*) answer service-list.json ;;
  *) echo "unexpected np $args" >&2; exit 1 ;;
esac
STUB
  cat >"$BATS_TEST_TMPDIR/bin/tofu" <<'STUB'
#!/bin/bash
dir=""
for a in "$@"; do
  case "$a" in -chdir=*) dir="${a#-chdir=}" ;; esac
done
vars="$dir/terraform.tfvars.json"
case "${2:-}" in
  plan)
    if grep -q azurerm_user_assigned_identity "$dir/main.tf" 2>/dev/null; then
      name=$(jq -r .identity_name "$vars")
      if [ -f "$FIXTURES/missing-$name" ]; then echo "Error: identity was not found" >&2; exit 1; fi
      if [ -f "$FIXTURES/mismatch-$name" ]; then echo "Error: Resource postcondition failed" >&2; exit 1; fi
      if [ -f "$FIXTURES/foreign-$name" ]; then echo "Error: Resource postcondition failed: Managed identity $name does not carry the tags" >&2; exit 1; fi
    fi ;;
  show) echo '{}' ;;
  apply) echo "apply $(jq -r .object_id "$vars")" >>"$FIXTURES/tofu.log" ;;
  destroy) echo "destroy $(jq -r .object_id "$vars")" >>"$FIXTURES/tofu.log" ;;
esac
exit 0
STUB
  chmod +x "$BATS_TEST_TMPDIR/bin/np" "$BATS_TEST_TMPDIR/bin/tofu"
  export PATH="$BATS_TEST_TMPDIR/bin:$PATH"

  export ARM_CLIENT_ID="00000000-0000-0000-0000-000000000001"
  export ARM_CLIENT_SECRET="REDACTED"
  export ARM_TENANT_ID="00000000-0000-0000-0000-000000000002"
  export ARM_SUBSCRIPTION_ID="00000000-0000-0000-0000-000000000000"
  export REDIS_RESOURCE_GROUP="rg-example"
  export REDIS_APP_IDENTITY_RESOURCE_GROUP="rg-identities"
  unset AZURE_FEDERATED_TOKEN_FILE AZURE_TFSTATE_STORAGE_ACCOUNT AZURE_TFSTATE_CONTAINER
}

fixture() { # <file> <json>
  printf '%s' "$2" >"$FIXTURES/$1"
}

resource_id() { # <identity name>
  printf '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-identities/providers/Microsoft.ManagedIdentity/userAssignedIdentities/%s' "$1"
}

scope() { # <id> <environment> <instance id> [status] [application id]
  jq -nc --argjson id "$1" --arg env "$2" --arg inst "$3" --arg status "${4:-active}" --arg app "${5:-10}" \
    '{id: $id, application_id: ($app | tonumber), status: $status, instance_id: $inst,
      nrn: "organization=1:account=2:namespace=3:application=\($app):scope=\($id)",
      dimensions: {environment: $env}}'
}

scope_service() { # <identity name> <principal id> <scope id> [application id]
  jq -nc --arg name "$1" --arg p "$2" --arg r "$(resource_id "$1")" --arg sid "$3" --arg app "${4:-10}" \
    '{type: "scope", entity_nrn: "organization=1:account=2:namespace=3:application=\($app):scope=\($sid)",
      attributes: {scope_identity: {namespace: "example", name: $name, principal_id: $p,
      client_id: "00000000-0000-0000-0000-00000000000c", resource_id: $r}}}'
}

stored() { # <identity name> <principal id>
  jq -nc --arg name "$1" --arg p "$2" --arg r "$(resource_id "$1")" '{name: $name, principal_id: $p, resource_id: $r}'
}

LINK_ATTRIBUTES='{}'
link_fixture() { # <dimensions> [scope id] [stored attributes]
  LINK_ATTRIBUTES="${3:-}"
  [ -n "$LINK_ATTRIBUTES" ] || LINK_ATTRIBUTES='{}'
  jq -nc --argjson dims "$1" --arg scope "${2:-}" --argjson attrs "$LINK_ATTRIBUTES" \
    '{id: "link-1", status: "active", entity_nrn: "organization=1:account=2:namespace=3:application=10",
      dimensions: $dims, scope_id: (if $scope == "" then null else ($scope | tonumber) end), attributes: $attrs}' \
    >"$FIXTURES/link.json"
}

other_link() { # <id> <status> <authentication> <dimensions> [attributes] [scope id] [application id]
  local attrs="${5:-}"
  [ -n "$attrs" ] || attrs='{}'
  jq -nc --arg id "$1" --arg status "$2" --arg auth "$3" --argjson dims "$4" --argjson attrs "$attrs" \
    --arg scope "${6:-}" --arg app "${7:-10}" \
    '{id: $id, status: $status, entity_nrn: "organization=1:account=2:namespace=3:application=\($app)",
      dimensions: $dims, scope_id: (if $scope == "" then null else ($scope | tonumber) end),
      attributes: ({authentication: $auth} + $attrs)}'
}

run_action() { # <create|update|delete> <script>
  export CONTEXT
  CONTEXT=$(jq -nc --arg type "$1" --argjson attrs "$LINK_ATTRIBUTES" \
    '{id: "action-1", type: $type, service: {id: "svc-1", slug: "cache"}, link: {id: "link-1", attributes: $attrs},
      parameters: {authentication: ($attrs.authentication // "entra_id")}}')
  run bash "$SERVICE_PATH/scripts/$2"
}

# The object ids granted (applied) or revoked (destroyed), sorted, comma-separated.
granted() { grep '^apply ' "$FIXTURES/tofu.log" 2>/dev/null | cut -d' ' -f2 | sort -u | paste -sd, - || true; }
revoked() { grep '^destroy ' "$FIXTURES/tofu.log" 2>/dev/null | cut -d' ' -f2 | sort -u | paste -sd, - || true; }

patched() { # <jq expression on the patched attributes>
  jq -r ".attributes | $1" "$FIXTURES/patch.json"
}

action_results() { # <jq expression on the results written to the link action>
  jq -r "$1" "$FIXTURES/results.json"
}
