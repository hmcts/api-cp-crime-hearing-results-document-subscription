api_mgmt_rg   = "rg-sps-platform-prod"
api_mgmt_name = "sps-api-mgmt-prod"

apim_product = {
  name                          = "cp-crime-hearing-results"
  subscription_required         = true
  subscriptions_limit           = 20
  approval_required             = false
  published                     = true
  product_access_control_groups = ["developers", "administrators", "guests"]
}

entra_tenant_id = "0d0315f6-3c04-4edb-ac37-b05f580cc122"
entra_client_id = "8bfe962e-d4d1-4c29-a6a8-0623abdc14b2" # amp-api-hrds (prod)

apis = {
  hearingresults = {
    openapi_spec_path = "../src/main/resources/openapi/openapi-spec.yml"
    display_name      = "Crime Hearing Results Document Subscription API (hrds)"
    path              = "amp/hrds"
    service_host      = "ccp-marketplace.prd.lv.cjscp"
    service_path      = "/hrds"
    revision          = "1"
  }
}

# Swap the consumer's prod token for a CP live token before calling prd, which trusts CP live tokens only.
token_exchange = {
  tenant_id = "77f54315-6dde-4fe7-9e17-74762c3eb096" # CP live (mpd), serves prd
  audience  = "64659d81-e1ba-40e2-a09e-dc7928ef4ed2" # spn_amp_api_hrds_publisher (mpd)
  clients = {
    amp-test-external-client = {
      amp_client_id_ext_entra = "d932c612-2739-4852-911d-d02bec443e2a" # prod
      amp_client_id_cnp_entra = "c646f422-3667-4e7b-b21d-093a6c73c207"
      cp_access_app_name      = "amp-cpaccess-consumer-prod"
    }
  }
  # No per-client subscriptions here yet. Add consumers and subscription_key_vault_name, give clients
  # their keys, then remove this line.
  require_own_key = false
  # Live directory: never forward an unmapped consumer's prod token to prd; answer 403 instead.
  reject_unmapped = true
}
