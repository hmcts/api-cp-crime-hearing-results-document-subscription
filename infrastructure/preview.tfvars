api_mgmt_rg   = "rg-sps-platform-preview"
api_mgmt_name = "sps-api-mgmt-preview"

apim_product = {
  name                          = "cp-crime-hearing-results"
  subscription_required         = true
  subscriptions_limit           = 20
  approval_required             = false
  published                     = true
  product_access_control_groups = ["developers", "administrators", "guests"]
}

entra_tenant_id = "db827888-77df-4707-b3d9-24a3dfe32889"
entra_client_id = "2c447241-7c0d-427d-a8a3-7b455e35c143"

apis = {
  hearingresults = {
    openapi_spec_path = "../src/main/resources/openapi/openapi-spec.yml"
    display_name      = "Crime Hearing Results Document Subscription API (hrds)"
    path              = "amp/hrds"
    service_host      = "ccp-marketplace.sit.nl.cjscp"
    service_path      = "/hrds"
    revision          = "1"
  }
}

# Swap the consumer's stg token for a CP token before calling SIT.
token_exchange = {
  tenant_id = "e2995d11-9947-4e78-9de6-d44e0603518e" # CP nonlive (mdv), serves SIT
  audience  = "bff71afb-9651-445e-bec7-158796787815" # spn_amp_api_hrds_publisher (mdv)
  clients = {
    amp-test-external-client = {
      amp_client_id_ext_entra = "e5b947ce-a761-4373-a437-2e21447d4808" # stg
      amp_client_id_cnp_entra = "7b4c0825-444b-42fd-a2a1-08316b566194"
      cp_access_app_name      = "amp-cpaccess-consumer-preview"
    }
  }
  # No per-client subscriptions here yet. Add consumers and subscription_key_vault_name, give clients
  # their keys, then remove this line.
  require_own_key = false
}
