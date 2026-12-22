#!/usr/bin/env bats
# Tests of the entra_id link scripts (link_apply, link_delete) and lib/identity: which
# scopes a link covers, which identities it grants and revokes. np and tofu are stubbed
# (test_helper.bash); nothing reaches nullplatform or Azure.

load test_helper

P1="aaaaaaaa-0000-0000-0000-000000000001"
P2="aaaaaaaa-0000-0000-0000-000000000002"
P3="aaaaaaaa-0000-0000-0000-000000000003"

setup() {
  helper_setup
  fixture service-redis.json '{"id":"svc-1","entity_nrn":"organization=1:account=2:namespace=3:application=99"}'
  fixture service-list.json '{"results":[{"attributes":{"redis_host":"np-cache.example.redis.azure.net","redis_port":"10000"}}]}'
  # Scopes of application 10: two in development (one shared identity), one in production
  # with an identity of its own, one deleted, one without an identity.
  fixture scopes.json "{\"results\":[
    $(scope 101 development inst-101),
    $(scope 102 Development inst-102),
    $(scope 103 production inst-103),
    $(scope 104 development inst-104 deleted),
    $(scope 105 development inst-105)]}"
  fixture service-inst-101.json "$(scope_service np-10-development "$P1" 101)"
  fixture service-inst-102.json "$(scope_service np-10-development "$P1" 102)"
  fixture service-inst-103.json "$(scope_service np-scope-103 "$P3" 103)"
  fixture service-inst-104.json "$(scope_service np-scope-104 "$P2" 104)"
  fixture service-inst-105.json '{"attributes":{}}'
  for id in 101 102 103 104 105; do
    fixture "scope-$id.json" "$(jq -c --arg id "$id" '.results[] | select((.id | tostring) == $id)' "$FIXTURES/scopes.json")"
  done
  fixture links.json '{"results":[]}'
}

@test "link to dimensions: grants the distinct identities of the matching scopes, case-insensitively" {
  link_fixture '{"environment":"development"}'
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P1" ]
  [ "$(patched '.redis_identities | map(.principal_id) | join(",")')" = "$P1" ]
  [[ "$output" == *"scope 105 publishes no Azure managed identity"* ]]
}

@test "link to dimensions: deleted scopes are left out" {
  link_fixture '{"environment":"development"}'
  run_action create link_apply
  [ "$status" -eq 0 ]
  [[ "$(granted)" != *"$P2"* ]]
}

@test "link without dimensions covers every scope of the application" {
  link_fixture '{}'
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P1,$P3" ]
}

@test "the scope list may also come as a plain array" {
  fixture scopes.json "$(jq -c '.results' "$FIXTURES/scopes.json")"
  link_fixture '{}'
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P1,$P3" ]
}

@test "link to a scope: only that scope" {
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P3" ]
}

@test "link to a scope of another application fails" {
  fixture scope-103.json '{"id":103,"application_id":11,"nrn":"organization=1:account=2:namespace=3:application=11:scope=103","instance_id":"inst-103"}'
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"belongs to application '11', not 10"* ]]
  [ -z "$(granted)" ]
}

@test "the link exports no user and stores what it granted, not exported" {
  link_fixture '{"environment":"production"}'
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(patched '.redis_user // "none"')" = "none" ]
  [ "$(patched '.redis_identity // "none"')" = "none" ]
  [ "$(patched '.redis_auth_mode')" = "entra_id" ]
  [ "$(patched '.redis_identities[0] | [.name, .principal_id, .resource_id] | join(" ")')" = \
    "np-scope-103 $P3 $(resource_id np-scope-103)" ]
}

@test "no covered scope with an identity: nothing granted, the link does not fail" {
  link_fixture '{"environment":"staging"}'
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ -z "$(granted)" ]
  [ "$(patched '.redis_identities | length')" = "0" ]
  [[ "$output" == *"covers no scope that publishes an Azure managed identity"* ]]
}

@test "a published identity missing in Azure fails the link" {
  touch "$FIXTURES/missing-np-scope-103"
  link_fixture '{"environment":"production"}'
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"does not exist in Azure"* ]]
  [ -z "$(granted)" ]
}

@test "a published identity with another principal id in Azure fails the link" {
  touch "$FIXTURES/mismatch-np-scope-103"
  link_fixture '{"environment":"production"}'
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"does not have the published principal id"* ]]
  [ -z "$(granted)" ]
}

@test "a malformed published resource id fails the link" {
  fixture service-inst-103.json "$(scope_service x "$P3" 103 | jq -c '.attributes.scope_identity.resource_id = "/subscriptions/x"')"
  link_fixture '{"environment":"production"}'
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"is not a user-assigned managed identity"* ]]
}

@test "grants are keyed per principal id" {
  link_fixture '{"environment":"production"}'
  run_action create link_apply
  [ "$status" -eq 0 ]
  [[ "$output" == *"output/state/svc-1/access/$P3.tfstate"* ]]
}

@test "link-update revokes what the link no longer covers" {
  link_fixture '{"environment":"production"}' "" "{\"authentication\":\"entra_id\",\"redis_identities\":[$(stored np-10-development "$P1")]}"
  run_action update link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P3" ]
  [ "$(revoked)" = "$P1" ]
}

@test "link-update keeps what another active entra_id link still covers" {
  link_fixture '{"environment":"production"}' "" "{\"authentication\":\"entra_id\",\"redis_identities\":[$(stored np-10-development "$P1")]}"
  fixture links.json "{\"results\":[
    $(other_link link-2 active entra_id '{"environment":"development"}'),
    $(other_link link-3 archived entra_id '{"environment":"production"}')]}"
  run_action update link_apply
  [ "$status" -eq 0 ]
  [ -z "$(revoked)" ]
  [[ "$output" == *"keeps its access"* ]]
}

@test "link-update keeps what another link stored as granted, even if it no longer covers it" {
  link_fixture '{"environment":"production"}' "" "{\"authentication\":\"entra_id\",\"redis_identities\":[$(stored np-10-development "$P1")]}"
  fixture links.json "{\"results\":[$(other_link link-2 active entra_id '{"environment":"staging"}' "{\"redis_identities\":[$(stored np-10-development "$P1")]}")]}"
  run_action update link_apply
  [ "$status" -eq 0 ]
  [ -z "$(revoked)" ]
}

@test "an access_key link does not keep an identity" {
  link_fixture '{"environment":"production"}' "" "{\"authentication\":\"entra_id\",\"redis_identities\":[$(stored np-10-development "$P1")]}"
  fixture links.json "{\"results\":[$(other_link link-2 active access_key '{"environment":"development"}')]}"
  run_action update link_apply
  [ "$status" -eq 0 ]
  [ "$(revoked)" = "$P1" ]
}

@test "unlink revokes what the link covers and what it stored" {
  link_fixture '{"environment":"production"}' "" "{\"authentication\":\"entra_id\",\"redis_identities\":[$(stored np-10-development "$P1")]}"
  run_action delete link_delete
  [ "$status" -eq 0 ]
  [ "$(revoked)" = "$P1,$P3" ]
}

@test "unlink of a link made before redis_identities revokes its redis_user" {
  link_fixture '{"environment":"staging"}' "" "{\"authentication\":\"entra_id\",\"redis_user\":\"$P2\",\"redis_identity\":\"np-10-staging\"}"
  run_action delete link_delete
  [ "$status" -eq 0 ]
  [ "$(revoked)" = "$P2" ]
}

@test "unlink keeps an identity another link of another application covers" {
  fixture scope-201.json "$(scope 201 production inst-201 active 11)"
  fixture service-inst-201.json "$(scope_service np-scope-103 "$P3" 201 11)"
  link_fixture '{"environment":"production"}' "" '{"authentication":"entra_id"}'
  fixture links.json "{\"results\":[$(other_link link-2 active entra_id '{}' '{}' 201 11)]}"
  run_action delete link_delete
  [ "$status" -eq 0 ]
  [ -z "$(revoked)" ]
}

@test "unlink: an identity that no longer exists in Azure is still revoked by its principal" {
  touch "$FIXTURES/missing-np-scope-103"
  link_fixture '{"environment":"production"}' "" '{"authentication":"entra_id","redis_identities":[{"name":"np-scope-103","principal_id":"'"$P3"'","resource_id":""}]}'
  run_action delete link_delete
  [ "$status" -eq 0 ]
  [[ "$(revoked)" == *"$P3"* ]]
}

@test "unlink: when other links cannot be resolved, nothing is revoked and the unlink goes on" {
  link_fixture '{"environment":"production"}' "" '{"authentication":"entra_id"}'
  fixture links.json "{\"results\":[$(other_link link-2 active entra_id '{}' '{}' 999)]}"
  run_action delete link_delete
  [ "$status" -eq 0 ]
  [ -z "$(revoked)" ]
  [[ "$output" == *"none was revoked"* ]]
}

@test "link-update: when other links cannot be resolved, it fails without revoking" {
  link_fixture '{"environment":"production"}' "" "{\"authentication\":\"entra_id\",\"redis_identities\":[$(stored np-10-development "$P1")]}"
  fixture links.json "{\"results\":[$(other_link link-2 active entra_id '{}' '{}' 999)]}"
  run_action update link_apply
  [ "$status" -ne 0 ]
  [ -z "$(revoked)" ]
  [ ! -f "$FIXTURES/patch.json" ]
}

@test "access_key links are unchanged" {
  fixture service-list.json '{"results":[{"attributes":{"redis_host":"h.example","redis_port":"10000","redis_access_key":"REDACTED"}}]}'
  link_fixture '{"environment":"production"}' "" '{"authentication":"access_key"}'
  run_action update link_apply
  [ "$status" -eq 0 ]
  [ "$(patched '.redis_auth')" = "REDACTED" ]
  [ -z "$(granted)" ]
}

@test "link: a scope_identity read from a service that is not the scope's own is refused" {
  fixture service-inst-103.json "$(scope_service np-scope-103 "$P3" 999)"
  link_fixture '{"environment":"production"}'
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"not to the scope"* ]]
  [ -z "$(granted)" ]
}

@test "link: an identity outside the resource group of the scopes' identities is refused" {
  fixture service-inst-103.json "$(scope_service np-scope-103 "$P3" 103 | jq -c '.attributes.scope_identity.resource_id |= sub("rg-identities"; "rg-other")')"
  link_fixture '{"environment":"production"}'
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"not in the resource group of the scopes' identities"* ]]
  [ -z "$(granted)" ]
}

@test "link: the resource group is compared case-insensitively" {
  fixture service-inst-103.json "$(scope_service np-scope-103 "$P3" 103 | jq -c '.attributes.scope_identity.resource_id |= sub("rg-identities"; "RG-Identities")')"
  link_fixture '{"environment":"production"}'
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P3" ]
}

@test "link: an identity not tagged for the application and its scopes is refused" {
  touch "$FIXTURES/foreign-np-scope-103"
  link_fixture '{"environment":"production"}'
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"is not tagged as an identity of application 10"* ]]
  [ -z "$(granted)" ]
}

@test "link: entra_id needs the resource group of the scopes' identities" {
  unset REDIS_APP_IDENTITY_RESOURCE_GROUP
  link_fixture '{"environment":"production"}'
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"REDIS_APP_IDENTITY_RESOURCE_GROUP"* ]]
}

@test "unlink: works without the resource group setting, revoking what the link stored" {
  unset REDIS_APP_IDENTITY_RESOURCE_GROUP
  link_fixture '{"environment":"production"}' "" '{"authentication":"entra_id","redis_identities":['"$(stored np-scope-103 "$P3")"']}'
  run_action delete link_delete
  [ "$status" -eq 0 ]
  [ "$(revoked)" = "$P3" ]
}

@test "link: the attributes are also the action's results, so the action's parameters do not replace them" {
  link_fixture '{"environment":"development"}'
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(cat "$FIXTURES/action-id")" = "action-1" ]
  [ "$(action_results '.redis_identities | map(.principal_id) | join(",")')" = "$P1" ]
  [ "$(action_results '.redis_host')" = "np-cache.example.redis.azure.net" ]
  [ "$(action_results 'has("redis_user")')" = "false" ]
}
