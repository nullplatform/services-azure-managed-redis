# services-azure-managed-redis

Nullplatform **dependency service** that creates an **Azure Managed Redis** instance in an existing resource
group, with a public TLS endpoint and access key authentication. Each linked application receives the host,
the port and the instance's access key as environment variables named `<SLUG>_REDIS_*`, where `<SLUG>` is the
service's slug in upper case.

## What it does

| Capability | Notes |
| :---- | :---- |
| Instance | One Azure Managed Redis (`Microsoft.Cache/redisEnterprise`) per service, in the **Balanced** tier |
| Size | `Balanced_B0` (default), `B1`, `B3` or `B5`. Can be raised after creation; a change Azure can only make by recreating the instance (for example a smaller size) is refused |
| Eviction policy | Redis `maxmemory-policy`, default `VolatileLRU`. Editable |
| High availability | On by default. Fixed after creation (changing it recreates the instance) |
| Clustering policy | `EnterpriseCluster` (default: a single endpoint, any Redis client) or `OSSCluster` (cluster-aware clients). Fixed after creation |
| Network | Public endpoint (`<name>.<region>.redis.azure.net`), **TLS only**. Managed Redis sets no minimum TLS version nor Redis version to choose |
| Name | `np-<service slug>-<first 8 characters of the service id>`, fixed after creation |
| Delete | Refused while applications are still linked; then deletes the instance **with its data** |
| State | OpenTofu, in an Azure Storage container when configured (key `azure-managed-redis/<service id>/redis.tfstate`), on the worker's disk otherwise. Update and delete re-import the instance when the local state was lost |

Creating an instance takes a while: 15 to 30 minutes is common, and the provider allows up to 45.

## Links

**Connect** (`unique`: one per application) hands the instance's connection to the application.
nullplatform names each variable `<service slug>_<attribute>` in upper case, so a service `orders-cache`
delivers `ORDERS_CACHE_REDIS_HOST`:

| Variable | Value |
| :---- | :---- |
| `<SLUG>_REDIS_HOST` | `<name>.<region>.redis.azure.net` |
| `<SLUG>_REDIS_PORT` | The database port (`10000`) |
| `<SLUG>_REDIS_TLS` | `true`: connect with TLS (`rediss://`) |
| `<SLUG>_REDIS_AUTH_MODE` | `access_key` or `entra_id`, the link's authentication |
| `<SLUG>_REDIS_AUTH` | `access_key` only: the instance's **primary access key**, as a secret variable |

Each link chooses how its application signs in, when it is created (**Authentication**; a link-update keeps
it): `access_key` (the default) hands over the instance's access key, `entra_id` grants the managed
identities of the application's scopes and hands over no secret (see [Entra ID](#entra-id)). Both work on the same instance,
so links of different applications can use either.

**The access key is shared.** Managed Redis keys belong to the instance, not to a link: every linked
application gets the same key, and unlinking removes the variables but does not revoke it. To cut an
application off at once, regenerate the key in Azure and run an update of the service, then a
link-update of the remaining links, so they get the new key.

### Entra ID

An `entra_id` link grants the **managed identities of the scopes it covers** data access to the instance
(an access policy assignment of the `default` policy on its database). Nothing secret is handed over: the
application gets a token for `https://redis.azure.com/.default` as its scope's identity (the pod's
`AZURE_CLIENT_ID`) and signs in with `AUTH <object id> <token>`, where the user is the object id (`oid`
claim) of that token, renewing it before it expires. The Entra ID support of the Redis client libraries
(for example `redis-entraid` or `Microsoft.Azure.StackExchangeRedis`) does all of it. The link exports no
user: a link can cover scopes that run as different identities.

The scopes a link covers:

- a link to a **scope**: that scope, which must belong to the link's application;
- a link to **dimensions**: the application's scopes, not deleted, whose dimensions include every dimension
  of the link (values compared case-insensitively). A link without dimensions covers all of them.

Each scope run by [nullplatform/scopes](https://github.com/nullplatform/scopes) with `IAM.MODE azure`
publishes its managed identity in the `scope_identity` attribute of its service (`principal_id`,
`resource_id`, ...). Whether it is the scope's own identity or one shared by several scopes is up to the
scope, and so is its name: the link never builds or checks identity names. It takes what is published and,
before granting it, checks that:

- the value comes from the scope's own service (the service's entity is that scope);
- the identity is in the resource group of the scopes' identities (`REDIS_APP_IDENTITY_RESOURCE_GROUP`, the
  scopes' `IAM.AZURE.RESOURCE_GROUP`) in the worker's subscription;
- in Azure, the identity exists at that `resource_id` with that `principal_id`, and carries the tags the scopes
  put on their identities: `application_id` of the link's application and, on a scope's own identity,
  `scope_id` of a scope that published it.

So:

- the application's scopes run with `IAM.MODE azure`; a scope that publishes no identity (another IAM mode,
  or a scope created before it published one, until its next update) is left out with a warning;
- the link fails when a published identity fails any of those checks (for one that was recreated, update
  the scope so it publishes its current identity, then the link);
- a link that covers no scope with an identity grants nothing and does not fail. A **scope created after the
  link** gets access on the **next update of the link**;
- the worker reads the identities: it needs `Reader` where the scopes create them (below);
- a link-update grants what the link covers now and revokes what it granted before and no longer covers;
  unlinking revokes what it covers or granted. In both cases an identity keeps its access while another
  active `entra_id` link of the service granted it or covers it.

Entra ID sign-in is always on in Managed Redis; the access keys stay on too, for the `access_key` links. So
an `entra_id` link does not make the instance keyless: whoever holds the key of an `access_key` link (or
can read it in Azure) still gets in.

What a link grants is always derived again from the scopes it covers and checked in Azure. The link stores,
without exporting it, the identities it granted (`redis_identities`), only to know what to revoke later. It also
writes them as the results of its action, since nullplatform writes an action's results over the link's attributes
when the action ends. The
OpenTofu state of each grant is per identity (key `azure-managed-redis/<service id>/access/<principal id>.tfstate`;
an assignment Azure already has is imported, not created again), and an apply that would delete an
assignment is refused.

## Layout

```
azure-managed-redis/
  entrypoint/   entrypoint (agent calls it), service and link (route an action to its workflow)
  workflows/    one YAML per action: create, update, delete, read, link, link-update, unlink
  scripts/      one script per action; lib/context (configuration, the service's instance), lib/identity
                (the scope identities of an entra_id link), lib/links (the service's links, listed
                from its account) and lib/tofu
  deployment/   OpenTofu: the Azure Managed Redis instance
  identity/     OpenTofu, read only: a managed identity a scope published, checked in Azure (entra_id links)
  access/       OpenTofu: the Entra ID access of a scope identity (entra_id links)
  specs/        service-spec.json.tpl, links/connect.json.tpl and requirements/azure (the worker's Azure role)
  tests/        bats tests of the link scripts, with np and tofu stubbed (`bats azure-managed-redis/tests`)
  publish/      publishes the service as the package np-azure-managed-redis (release workflow only)
  values.yaml   static configuration, optional
Dockerfile      worker image: worker-bridge + OpenTofu + this service
mise.toml       run it on your machine as a package (`np package run`)
```

## Configuration

The worker's environment, set by the organization when installing (see below):

| Variable | Required | Purpose |
| :---- | :---- | :---- |
| `REDIS_RESOURCE_GROUP` | yes, or `RESOURCE_GROUP` | The existing resource group the instances are created in |
| `REDIS_LOCATION` | no | Azure region (short name, e.g. `eastus2`); defaults to the resource group's |
| `AZURE_SUBSCRIPTION_ID` | yes, or `ARM_SUBSCRIPTION_ID` | The subscription. The workload identity webhook does not set it |
| `AZURE_FEDERATED_TOKEN_FILE`, `AZURE_CLIENT_ID`, `AZURE_TENANT_ID` | workload identity (recommended) | Set by the AKS workload identity webhook when the worker runs with a federated ServiceAccount; nothing to configure by hand. See [Azure identity](#azure-identity) |
| `ARM_CLIENT_ID`, `ARM_CLIENT_SECRET`, `ARM_TENANT_ID` | client secret, instead | A service principal (`AZURE_*` names work too). Used only when there is no federated token |
| `AZURE_TFSTATE_STORAGE_ACCOUNT`, `AZURE_TFSTATE_CONTAINER` | no, but set them beyond a trial | Where the OpenTofu state lives. Without them it stays on the worker's disk and is lost with the pod |
| `AZURE_TFSTATE_RESOURCE_GROUP` | no | Resource group of that storage account; defaults to `REDIS_RESOURCE_GROUP` |
| `REDIS_APP_IDENTITY_RESOURCE_GROUP` | for `entra_id` links | Resource group, in the same subscription, where the scopes create the managed identities they publish: the scopes' `IAM.AZURE.RESOURCE_GROUP`. An identity published elsewhere is not granted |

[`values.yaml`](./azure-managed-redis/values.yaml) can pin the resource group and the region; a value there
wins over the environment (and `app_identity_resource_group`, for `REDIS_APP_IDENTITY_RESOURCE_GROUP`).

## Install in your organization

The service is published as the package `np-azure-managed-redis` (specification "Azure Managed Redis"),
visible to every organization. How installing a package works, how to upgrade and when to fork instead
are in the [package installation guide](https://docs.nullplatform.com/docs/packages/install).

Installing it touches two layers:

| Layer | What | Module |
| :---- | :---- | :---- |
| infrastructure (Azure credentials) | The worker's role on the resource group and the tfstate container | [`azure-managed-redis/specs/requirements/azure`](./azure-managed-redis/specs/requirements/azure) |
| nullplatform (nullplatform API key) | The installation of the package and the agent channel | tofu-modules' `service_package_installation` |

Pick ONE release of this repository (the latest is on its
[releases page](https://github.com/nullplatform/services-azure-managed-redis/releases)) and use its version in
every `ref` and `package_version` below: the role is the one the worker of that same release needs.

```hcl
# ── infrastructure layer ─────────────────────────────────────────────
# Run with an identity that can create role definitions and role assignments on the resource group (Owner
# or User Access Administrator there) and, with workload_identity, managed identities in the
# identity's resource group (Managed Identity Contributor there).
module "managed_redis_requirements" {
  source = "git::https://github.com/nullplatform/services-azure-managed-redis.git//azure-managed-redis/specs/requirements/azure?ref=vX.Y.Z"

  # The worker's identity for AKS Workload Identity, created here (see "Azure identity").
  # For an identity managed elsewhere, set principal_id = "<its object id>" instead.
  workload_identity = {
    resource_group_name  = "<resource group of the identity>"
    location             = "<region>"
    oidc_issuer_url      = "<the AKS cluster's oidc_issuer_url>"
    kubernetes_namespace = "<the agent's worker namespace>"
  }

  resource_group_id    = "<the resource group's id>"
  tfstate_container_id = "<the tfstate container's Resource Manager id>" # null without Azure state

  # To offer entra_id links: the resource group where the scopes create their identities.
  app_identities_resource_group_id = "<its id>" # null when no link uses entra_id
}

# ── agent ────────────────────────────────────────────────────────────
# In tofu-modules' nullplatform/agent (v9.28.0 or later): the worker runs with its own
# ServiceAccount, federated with the managed identity; the module labels the pod for
# workload identity. The package must NOT also be in worker_orchestrated_packages.
  worker_service_accounts = [module.managed_redis_requirements.worker_service_account]

  worker = {
    patches = [{
      target = { package = "np-azure-managed-redis" }
      merge = {
        spec = {
          containers = [{
            name = "worker"
            env = [
              { name = "AZURE_SUBSCRIPTION_ID",         value = "<subscription id>" },
              { name = "REDIS_RESOURCE_GROUP",          value = "<resource group>" },
              { name = "AZURE_TFSTATE_STORAGE_ACCOUNT", value = "<tfstate account>" },
              { name = "AZURE_TFSTATE_CONTAINER",       value = "<tfstate container>" },
              # entra_id links: the scopes' IAM.AZURE.RESOURCE_GROUP
              { name = "REDIS_APP_IDENTITY_RESOURCE_GROUP", value = "<resource group of the scopes' identities>" },
            ]
          }]
        }
      }
    }]
  }

# ── nullplatform layer ───────────────────────────────────────────────
module "azure_managed_redis" {
  source = "git::https://github.com/nullplatform/tofu-modules.git//nullplatform/service_package_installation?ref=v9.16.0"

  nrn                  = var.nrn
  package_slug         = "np-azure-managed-redis"
  package_version      = "X.Y.Z" # a release of this repository, without the v
  agent_tags_selectors = { cluster = "runtime" } # must match the agent's TAGS
}
```

No secret reaches the worker: the workload identity webhook projects a token for the ServiceAccount, and
the service signs in with it (OpenTofu's `use_oidc`), for the Azure resources and for the state alike. To
use a client secret instead, keep the package in `worker_orchestrated_packages` and add
`envFrom = [{ secretRef = { name = "<secret with ARM_CLIENT_ID, ARM_CLIENT_SECRET, ARM_TENANT_ID>" } }]`
to the `worker` container of the patch.

Prerequisites: an agent whose `TAGS` match the channel's `tags_selectors`, with
`public.ecr.aws/nullplatform/*` in `worker.allowedRegistries`, an existing resource group, and the
`Microsoft.Cache` resource provider registered in the subscription (the worker does not register it).

### Azure identity

The worker authenticates with **AKS Workload Identity**: no client secret exists to store or rotate. With
`workload_identity` set, the [requirements module](./azure-managed-redis/specs/requirements/azure) creates:

- a user-assigned managed identity (`id-np-worker-azure-managed-redis` by default), which gets the roles below;
- its federated credential for `system:serviceaccount:<kubernetes_namespace>:np-worker-azure-managed-redis`, the ServiceAccount the
  worker runs as;
- the output `worker_service_account`, the `worker_service_accounts` entry of the agent: the agent module
  creates that ServiceAccount, annotated with the identity's client id, and labels the worker pod with
  `azure.workload.identity/use: "true"`.

The cluster needs its OIDC issuer and workload identity on (`oidc_issuer_enabled` and
`workload_identity_enabled` of `azurerm_kubernetes_cluster`). If the namespace or the ServiceAccount name
do not match the pod's, the sign-in fails with `AADSTS70021` (no matching federated identity record): the
module and the agent take the name from the same output, so only `kubernetes_namespace` must be right.

How the service picks the identity, in `scripts/lib/context`: when `AZURE_FEDERATED_TOKEN_FILE` is set it
uses workload identity, with the webhook's `AZURE_CLIENT_ID` and `AZURE_TENANT_ID`, and ignores any client
secret in the environment; otherwise it needs `ARM_CLIENT_SECRET` (or `AZURE_CLIENT_SECRET`). The OpenTofu
state is read through Entra ID too (`use_azuread_auth`), so the identity needs no storage account keys.

### Azure permissions

The [requirements module](./azure-managed-redis/specs/requirements/azure) grants the worker's identity, **on
the resource group**, a custom role with exactly these (granting **Contributor** there by hand works too):

- `Microsoft.Resources/subscriptions/resourceGroups/read` (the default region)
- `Microsoft.Cache/redisEnterprise/*` (instances and their database, including `databases/listKeys/action`
  to read the access key)
- `Microsoft.Cache/locations/*/read` (status of the long-running operations)

The custom role also covers the access policy assignments an `entra_id` link makes on the database
(`Microsoft.Cache/redisEnterprise/databases/accessPolicyAssignments/*`).

And `Storage Blob Data Contributor` on the tfstate container, when used, and `Reader` on the resource group where
the scopes create their managed identities, with `app_identities_resource_group_id` (an `entra_id` link reads
each identity it grants, to check it exists with the published principal id and tags).

## Local testing

The steps only need Azure credentials, so the service runs on your machine against a test resource group:
export `ARM_*` (or `AZURE_*`) and `REDIS_RESOURCE_GROUP` in your shell and use `np package run` (below),
which forwards them to the worker. Each push to a pull request also publishes
`beta/agent-plugins/services/azure-managed-redis:test-<branch>-<sha>` (see [Image tags](#image-tags)) to try the
change on an agent behind a channel no production workload selects.

The link scripts have [bats](https://github.com/bats-core/bats-core) tests that stub `np` and `tofu`, so
they reach neither nullplatform nor Azure: `bats azure-managed-redis/tests`. The OpenTofu modules have
`tofu test` suites (`cd azure-managed-redis/<module> && tofu init -backend=false && tofu test`).

## Run locally as a package

`np package run` runs this service on your machine the way production does: a
local controlplane-agent that registers with the platform, spawns the worker
image built from this repo, and hands it every action routed to it. No cluster,
no publish. The two tasks in `mise.toml` are the whole contract with the CLI:

| Command | Runs | Does |
|---|---|---|
| `np package build --image` | `mise run build:image` | Builds `azure-managed-redis-worker:dev` |
| `np package run` | `mise run run` | Builds the image, then starts the local agent |

Prerequisites: **Docker** with host networking (Linux as is; on Docker Desktop
enable *host networking*), **[mise](https://mise.jdx.dev)** (`mise trust` once
here), an **`NP_API_KEY`** for the agent to register with, and `np` from the
**alpha** channel, which carries `np package run`:

```bash
curl -fsSL https://cli.nullplatform.com/install.sh | VERSION=alpha sh   # ~/.local/bin/np
np package run --help                                                   # must list --no-forward-env
```

```bash
export NP_API_KEY=...
export ARM_CLIENT_ID=... ARM_CLIENT_SECRET=... ARM_TENANT_ID=... ARM_SUBSCRIPTION_ID=... REDIS_RESOURCE_GROUP=...
np package run --log-level DEBUG                          # Ctrl+C to stop
```

The agent is tagged `package:azure-managed-redis` and `local:<your user>`. It receives an
action only when the service's notification channel selects those tags, so
point a channel at `local:<your user>` to route work to your machine.

> **Tags decide who gets the work.** Never start a local agent with tags a
> production channel selects: it would receive production actions.

`np package run` forwards your shell's environment to the agent container,
minus what describes your machine (`PATH`, `HOME`, `DOCKER_*`, `KUBECONFIG`,
`AWS_PROFILE` and the other file-pointing AWS variables), and the `run` task
passes the same variables to the worker through an `NP_WORKER_RULES` entry.
Every secret in your shell crosses too, and is readable with `docker inspect`;
pass `--no-forward-env` to forward nothing.

| Variable | Default | Purpose |
|---|---|---|
| `NP_API_KEY` | required | The key the agent registers with (`--api-key` also sets it) |
| `NP_LOG_LEVEL` | `INFO` | Agent log level (`--log-level` also sets it) |
| `NP_PACKAGE_SLUG` | `azure-managed-redis` | The slug in the `package:<slug>` tag, when published under another slug |
| `NP_LOCAL_USER` | `$USER` | The value of the `local:<user>` tag |
| `NP_AGENT_IMAGE` | `controlplane-agent:latest` | The agent image; needs worker rules (0.11.1+) |

The local run never changes what the platform runs. To ship the change, merge
it: the release publishes the image and registers the artifact.

## CI

| Workflow | When | What |
|---|---|---|
| branch-validation | PR | branch named `feat/…`, `fix/…`, `chore/…` |
| conventional-commit | PR | commit messages (release-please reads them) |
| shellcheck | PR | every bash script |
| trivy | PR | IaC misconfiguration and image scan, to the Security tab |
| beta | PR (opened, push, reopened) | publish-test-image-oci: pushes `beta/<image>:test-<branch>-<short sha>` and registers it as a nullplatform artifact |
| release | push to `main` | release-please → build and push `vX.Y.Z` and `latest` to ECR Public → nullplatform artifact → GitHub release |
| auto-merge-release | after release | merges the release PR |
| delete-merged-branch | PR merged | deletes the pull request branch, unless another open PR still uses it (new repositories start with "Automatically delete head branches" disabled) |
| dependabot | daily / weekly | base image and shared workflow bumps |

## Image tags

| Image | Moved by | Use it to |
|---|---|---|
| `agent-plugins/services/<name>:vX.Y.Z` | its release, once | pin an exact version |
| `agent-plugins/services/<name>:latest` | each release | follow the last released version |
| `beta/agent-plugins/services/<name>:test-<branch>-<short sha>` | each push to a pull request of this repository | deploy a change to a test scope before merging it |

Beta images live in a separate repository that the beta role can write and the production role cannot, so a beta can never overwrite a released image. Pull requests from this repository can assume the beta role (fork and bot pull requests are skipped), and the tag carries the commit SHA, so two pull requests never overwrite each other by accident. Nothing deletes beta tags: they are ephemeral by convention. Each beta is also registered as its own nullplatform oci_image artifact (the `beta/` repository, under `NP_ARTIFACT_NRN`), separate from the release artifact, so it can be deployed to a test scope from the platform.

## Publishing

After adding the **Public ECR** service to the application, set in this repository:

| Name | Kind | Value |
|---|---|---|
| `AWS_ROLE_ARN_ECR_PUSH` | secret | the publisher role ARN the Public ECR service returns |
| `NP_ARTIFACT_NRN` | variable | the NRN of the organization that owns the artifacts |

`ARTIFACT_NP_API_KEY` comes from the organization. The release checks all three before building and fails with a clear error if one is missing. Beta images assume the role in the organization secret `AWS_BETA_ROLE_ARN` (no role is written in the workflow) and push to the image's `beta/` repository in ECR Public, which the dispatcher creates together with the production one. In this template repository neither workflow runs.
