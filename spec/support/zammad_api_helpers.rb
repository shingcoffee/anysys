# frozen_string_literal: true

module ZammadApiHelpers
  def zammad_url
    "http://zammad.test"
  end

  def zammad_token
    "test-token"
  end

  def configure_zammad!(**attrs)
    Support::ZammadSettings.delete_all
    stub_zammad_directory_defaults
    create(:support_zammad_settings, { api_token: zammad_token, base_url: zammad_url }.merge(attrs))
  end

  # Role catalog plus a lookup that answers for every locally mapped Zammad user
  # as a Customer-only member of its customer's organization. Examples that need
  # a different remote identity declare their own stub, which WebMock prefers.
  def stub_zammad_directory_defaults
    stub_request(:get, %r{\A#{Regexp.escape(zammad_url)}/api/v1/roles\?})
      .to_return(status: 200, body: [
        { id: 1, name: "Admin" }, { id: 2, name: "Agent" }, { id: 3, name: "Customer" }
      ].to_json, headers: { "Content-Type" => "application/json" })

    stub_request(:get, %r{\A#{Regexp.escape(zammad_url)}/api/v1/users/(\d+)\?expand=true\z}).to_return do |request|
      zammad_user_id = request.uri.path.split("/").last.to_i
      mapping = Support::ZammadUser.unscoped_by_tenant.find_by(zammad_user_id: zammad_user_id)
      org_id = mapping && Support::ZammadOrganization.unscoped_by_tenant.find_by(customer_id: mapping.customer_id)&.zammad_organization_id
      {
        status: 200,
        body: { id: zammad_user_id, organization_id: org_id, organization_ids: [], role_ids: [ 3 ] }.to_json,
        headers: { "Content-Type" => "application/json" }
      }
    end
  end

  def stub_zammad(method, path, status: 200, body: {}, headers: {})
    payload = body.is_a?(String) ? body : body.to_json
    content_type = headers["Content-Type"] || (body.is_a?(String) && !body.start_with?("{", "[") ? "application/octet-stream" : "application/json")
    stub_request(method, "#{zammad_url}#{path}").to_return(
      status: status,
      body: payload,
      headers: { "Content-Type" => content_type }.merge(headers)
    )
  end

  def stub_zammad_search(resource, query:, body: [])
    stub_request(:get, %r{\A#{Regexp.escape(zammad_url)}/api/v1/#{resource}/search\?})
      .with { |req| req.uri.query_values&.[]("query") == query }
      .to_return(status: 200, body: body.to_json, headers: { "Content-Type" => "application/json" })
  end
end

RSpec.configure do |config|
  config.include ZammadApiHelpers
end
