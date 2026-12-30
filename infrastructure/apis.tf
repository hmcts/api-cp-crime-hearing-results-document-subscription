locals {
  api_specs = {
    for api_key, api in var.apis :
    api_key => yamldecode(file(api.openapi_spec_path))
  }
}

module "apis" {
  for_each = var.apis

  source = "git::https://github.com/hmcts/cnp-module-api-mgmt-api.git?ref=master"

  api_mgmt_rg   = var.api_mgmt_rg
  api_mgmt_name = var.api_mgmt_name
  product_id    = module.product.product_id

  revision = each.value.revision

  display_name = coalesce(
    try(each.value.display_name, null),
    try(local.api_specs[each.key].info.title, null),
    each.key
  )

  name = coalesce(
    try(each.value.name, null),
    lower(replace(
      coalesce(
        try(local.api_specs[each.key].info.title, null),
        each.key
      ),
      "/[^0-9A-Za-z-]/",
      "-"
    ))
  )

  path = coalesce(
    try(each.value.path, null),
    lower(replace(each.key, "/[^0-9A-Za-z-]/", "-"))
  )

  api_description = try(local.api_specs[each.key].info.description, null)

  protocols             = each.value.protocols
  service_url           = "https://${each.value.service_host}.org.uk${each.value.service_path}"
  subscription_required = each.value.subscription_required
  api_type              = each.value.api_type

  swagger_url    = file(each.value.openapi_spec_path)
  content_format = "openapi"
}

resource "azurerm_api_management_api_policy" "api_policy" {
  for_each = var.apis

  api_name            = module.apis[each.key].name
  api_management_name = var.api_mgmt_name
  resource_group_name = var.api_mgmt_rg

  xml_content = templatefile("${path.module}/policies/api-policy.xml", {
    tenant_id = var.entra_tenant_id
    client_id = var.entra_client_id

    # Token exchange through the shared token-exchange fragment (see variables.tf). Off when null.
    token_exchange           = var.token_exchange != null
    token_exchange_tenant_id = try(var.token_exchange.tenant_id, "")
    token_exchange_audience  = try(var.token_exchange.audience, "")
    # A call with the wrong subscription key counts as unmapped, so require_own_key always rejects unmapped calls.
    token_exchange_reject_unmapped = try(var.token_exchange.reject_unmapped || var.token_exchange.require_own_key, false)
    token_exchange_require_own_key = try(var.token_exchange.require_own_key, false)
    # Matched on the subscription's ID, not its name: a name is only a label that anyone creating a
    # subscription can choose. Empty when the client has no subscription to this API, which matches no call.
    token_exchange_clients = [
      for name, client in try(var.token_exchange.clients, {}) : {
        amp_client_id_ext_entra = client.amp_client_id_ext_entra
        amp_client_id_cnp_entra = client.amp_client_id_cnp_entra
        subscription_id         = try(azurerm_api_management_subscription.api_subscriptions["${name}:${each.key}"].subscription_id, "")
      }
    ]
  })

  depends_on = [module.apis]
}
