api_mgmt_rg   = "rg-sps-platform-aat"
api_mgmt_name = "sps-api-mgmt-aat"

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
    service_host      = "ccp-marketplace.prp.lv.cjscp"
    service_path      = "/hrds"
    revision          = "1"
  }
}

# Token exchange to CP prp (CP live directory 77f54315-…): set once amp-cpaccess-consumer-aat has
# app.read/app.write on spn_amp_api_hrds_publisher in mpd (cpp-terraform-federation-credentials#78)
# and the mpd publisher client id is known. Until then aat passes the stg token through.
token_exchange = null
