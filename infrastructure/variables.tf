# ─── Variables injected automatically by the HMCTS GitHub Actions reusable workflow ───

variable "env" {
  type        = string
  description = "Environment name, injected by CI (e.g. sbox, dev, prod)."
  default     = ""
}

variable "product" {
  type        = string
  description = "Product name, injected by CI."
  default     = ""
}

variable "subscription" {
  type        = string
  description = "Azure subscription ID, injected by CI."
  default     = ""
}

variable "aks_subscription_id" {
  type        = string
  description = "AKS subscription ID, injected by CI."
  default     = ""
}

variable "tenant_id" {
  type        = string
  description = "Azure tenant ID, injected by CI."
  default     = ""
}

variable "builtFrom" {
  type        = string
  description = "Repository reference, injected by CI."
  default     = ""
}

variable "ci_service_principal_object_id" {
  type        = string
  description = "CI service principal object ID, injected by CI."
  default     = ""
}

# ─── Module-specific variables ───

variable "api_mgmt_rg" {
  type        = string
  description = "Resource group name of the target APIM instance."
}

variable "api_mgmt_name" {
  type        = string
  description = "Name of the target APIM instance."
}

variable "apim_product" {
  description = "Product configuration to create in APIM."
  type = object({
    name                          = string
    subscription_required         = optional(bool, true)
    subscriptions_limit           = optional(number, 20)
    approval_required             = optional(bool, true)
    published                     = optional(bool, true)
    product_access_control_groups = optional(list(string), [])
  })
}

variable "entra_tenant_id" {
  type        = string
  description = "Entra tenant ID used in the product JWT validation policy."
}

variable "entra_client_id" {
  type        = string
  description = "Entra client ID (audience) used in the product JWT validation policy."
}

variable "apis" {
  description = "Map of APIs to register in APIM. Details are sourced from the referenced OpenAPI spec file."
  type = map(object({
    openapi_spec_path     = string
    service_host          = string
    service_path          = optional(string, "")
    name                  = optional(string)
    display_name          = optional(string)
    path                  = optional(string)
    revision              = optional(string, "1")
    protocols             = optional(list(string), ["https"])
    subscription_required = optional(bool, true)
    api_type              = optional(string, "http")
    # Consumers that get an API-scoped APIM subscription; each key is stored in Key Vault.
    consumers = optional(list(string), [])
  }))

  validation {
    condition = alltrue(flatten([
      for api_key, api in var.apis : [
        for consumer in api.consumers : can(regex("^[0-9A-Za-z-]{1,90}$", "${api_key}-${consumer}"))
      ]
    ]))
    error_message = "API keys and consumer names may only contain letters, digits and hyphens (used in Key Vault secret names)."
  }
}

variable "subscription_key_vault_name" {
  type        = string
  description = "Key Vault (in api_mgmt_rg) where API subscription keys are stored as secrets. Required when any API has consumers."
  default     = null

  validation {
    condition     = var.subscription_key_vault_name != null || alltrue([for api in values(var.apis) : length(api.consumers) == 0])
    error_message = "subscription_key_vault_name must be set when any API has consumers."
  }
}

variable "token_exchange" {
  description = <<-EOT
    When set, the API policy includes APIM's shared token-exchange fragment (shared-platform-services-infra),
    which swaps the validated external token for a token from the backend's tenant before calling the backend.
    APIM's identity lives in that fragment; this API's tenant, audience and consumers are set here.
  EOT
  type = object({
    # Tenant that issues the backend token.
    tenant_id = string
    # Client ID of the backend API's app; the token is requested for "<audience>/.default".
    audience = string
    # The only place a client's IDs are listed. Keyed by client name, the same name used in an API's consumers.
    clients = optional(map(object({
      # Client ID of the client's app in AMP's external Entra tenant (external-entra-id): the azp of the
      # token it calls APIM with.
      amp_client_id_ext_entra = string
      # Client ID of the client's app in CNP's Entra tenant (central-app-registration). APIM exchanges the
      # token for one issued to this app before calling the backend.
      amp_client_id_cnp_entra = string
      # Name of that CNP Entra app, showing the consumer and environment. Must end in this environment's name.
      cp_access_app_name = string
    })), {})
    # true: every client must call with its own subscription key; any other call gets 403, including
    # from clients missing from clients. Set false only until an environment's clients have their own keys.
    require_own_key = optional(bool, true)
    # Only matters when require_own_key is false. true: a client missing from clients gets 403.
    # false: its request is forwarded unchanged, with the external token.
    reject_unmapped = optional(bool, false)
  })
  default = null

  validation {
    condition = var.token_exchange == null || alltrue([
      for id in concat(
        [try(var.token_exchange.tenant_id, ""), try(var.token_exchange.audience, "")],
        flatten([for client in values(try(var.token_exchange.clients, {})) : [client.amp_client_id_ext_entra, client.amp_client_id_cnp_entra]])
      ) : can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", id))
    ])
    error_message = "token_exchange tenant_id, audience and every client's amp_client_id_ext_entra and amp_client_id_cnp_entra must be lower-case GUIDs."
  }

  validation {
    condition = (
      length(distinct([for client in values(try(var.token_exchange.clients, {})) : client.amp_client_id_ext_entra])) ==
      length(try(var.token_exchange.clients, {}))
    )
    error_message = "Each token_exchange client must have a different amp_client_id_ext_entra."
  }

  # Catches a client copied from another environment's tfvars.
  validation {
    condition = alltrue([
      for client in values(try(var.token_exchange.clients, {})) :
      endswith(client.cp_access_app_name, "-${trimprefix(var.api_mgmt_name, "sps-api-mgmt-")}")
    ])
    error_message = "Each token_exchange client's cp_access_app_name must end in this environment's name, for example -sbox."
  }

  # Otherwise the policy would refuse every call from the missing client.
  validation {
    condition = !try(var.token_exchange.require_own_key, false) || (
      sort(distinct(flatten([for api in values(var.apis) : api.consumers]))) == sort(keys(try(var.token_exchange.clients, {})))
    )
    error_message = "With token_exchange require_own_key, every client must be a consumer of at least one API, and every consumer must be listed in clients."
  }
}
