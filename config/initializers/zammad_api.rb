# frozen_string_literal: true

require "zammad_api"

# The gem's resource lookup is ZammadAPI::Client#method_missing →
# ZammadAPI::Resources::<Name>. These resources are not shipped.
{ Webhook: "webhooks", Trigger: "triggers", Role: "roles" }.each do |name, path|
  ZammadAPI::Resources.const_set(name, Class.new(ZammadAPI::Resources::Base) { url "/api/v1/#{path}" })
end
