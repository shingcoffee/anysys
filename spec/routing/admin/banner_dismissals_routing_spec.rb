# frozen_string_literal: true

require "rails_helper"

RSpec.describe "admin/banner_dismissals routing", type: :routing do
  let(:cid) { "10000001" }

  it "routes POST create under the tenant admin prefix" do
    expect(post: "/#{cid}/admin/banner_dismissals").to route_to(
      controller: "admin/banner_dismissals",
      action: "create",
      customer_id: cid
    )
  end

  it "does not nest dismissals under the platform maintenance prefix" do
    expect(post: "/#{cid}/admin/maintenance/platform/banner_dismissals").not_to be_routable
  end

  it "routes GET banners (the live-refresh frame) under the tenant admin prefix" do
    expect(get: "/#{cid}/admin/banners").to route_to(controller: "admin/banners", action: "show", customer_id: cid)
  end
end
