# Infrastructure — APIM Registration

This directory contains Terraform to register the Hearing Results Document
Subscription API with the HMCTS Shared Platform Services APIM instance.

---

## What it does

| Resource | Description |
|---|---|
| APIM Product | `cp-crime-hearing-results` — subscription tier grouping APIs |
| APIM API | `hearingresultsdocumentsubscription` — registered from the OpenAPI spec at `src/main/resources/openapi/openapi-spec.yml` |

The OpenAPI spec is the single source of truth — display name, path, and operations
are all derived from it automatically.

### Scope

APIM fronts the inbound endpoints only — `GET /event-types` and
`POST /client-subscriptions`. The HMAC-SHA256 signed webhook callbacks defined in
the spec are delivered outbound from the service directly to subscriber-registered
URLs, so they do not traverse APIM and are not covered by the policy below.

---

## API policy

`policies/api-policy.xml` is applied at API level and enforces:

| Control | Setting |
|---|---|
| Entra JWT validation | `Authorization` header required; audience and issuer checked, `app.read` role required |
| Rate limit | 30 calls per 60 seconds |
| Quota | 500 calls per day |
| Backend concurrency | 10 concurrent requests |

Counter keys are suffixed `:hrds` so limits are counted per-subscription for this
API and not shared with other APIs on the same APIM instance.

---

## CI/CD

The `.github/workflows/terraform-infra.yaml` workflow runs automatically:

| Trigger | Action |
|---|---|
| Pull request to `main` | `terraform plan` — output posted as PR comment |
| Push to `main` | `terraform apply` |
| Manual dispatch | Choose `plan` or `apply` from the Actions tab |

Environments are discovered automatically from `*.tfvars` files — adding `dev.tfvars`
will add a dev deployment job with no further pipeline changes needed.

### Required GitHub Actions variables

These must be set on the repository (Settings → Secrets and variables → Variables):

| Variable | Description |
|---|---|
| `AZURE_CLIENT_ID_SBOX` | Client ID of the OIDC app registration for sbox |
| `AZURE_SUBSCRIPTION_ID_SBOX` | Azure subscription ID for sbox |
| `TFSTATE_STORAGE_ACCOUNT_NONPROD` | Storage account name for Terraform state (non-prod) |

Authentication uses OpenID Connect — no passwords or secrets are stored.

---

## Clients and subscription keys

A client is listed once per environment, in `token_exchange.clients`, keyed by its name. The same
name goes in the `consumers` list of each API it may call, which creates its subscription and stores
the key in Key Vault.

Each client has two IDs: `amp_client_id_ext_entra` (its app in AMP's external Entra, which it calls APIM
with) and `amp_client_id_cnp_entra` (its app in CNP's Entra, which APIM uses to call Common Platform
for it). `cp_access_app_name` is the name of that second app.

With `require_own_key = true` (the default) a call is only accepted when the token's client ID and
the subscription key belong to the same client. Anything else gets 403: another client's key, a
product key, or a client that is not listed. `terraform plan` fails if `clients` and `consumers` do
not list the same names.

To turn it on in an environment that has `require_own_key = false`:

1. Set `subscription_key_vault_name` and add the clients to `consumers`, then apply.
2. Give each client its own key and confirm they are using it.
3. Remove `require_own_key = false`.

---

## Running locally

```bash
az login
az account set --subscription <sbox-subscription-id>

cd infrastructure
terraform init
terraform plan -var-file=sbox.tfvars
terraform apply -var-file=sbox.tfvars
```

---

## Adding a new environment

1. Copy `sbox.tfvars` to `<env>.tfvars`
2. Update `api_mgmt_rg`, `api_mgmt_name`, and `service_host` for the target environment
3. Ensure the GitHub Actions variables for that environment are set on the repo
4. Raise a PR — the pipeline will pick up the new environment automatically
