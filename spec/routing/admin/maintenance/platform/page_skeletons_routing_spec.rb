# frozen_string_literal: true

require "rails_helper"

RSpec.describe "admin/maintenance/platform/page_skeletons routing", type: :routing do
  let(:cid)  { "81721200" }
  let(:ctrl) { "admin/maintenance/platform/page_skeletons" }
  let(:base) { "/#{cid}/admin/maintenance/platform/page_skeletons" }
  let(:key)  { "indigo_soft" }

  it "routes GET index" do
    expect(get: base).to route_to(controller: ctrl, action: "index", customer_id: cid)
  end

  it "routes GET new" do
    expect(get: "#{base}/new").to route_to(controller: ctrl, action: "new", customer_id: cid)
  end

  it "routes POST create" do
    expect(post: base).to route_to(controller: ctrl, action: "create", customer_id: cid)
  end

  it "routes GET edit" do
    expect(get: "#{base}/#{key}/edit").to route_to(controller: ctrl, action: "edit", customer_id: cid, key: key)
  end

  it "routes PATCH update" do
    expect(patch: "#{base}/#{key}").to route_to(controller: ctrl, action: "update", customer_id: cid, key: key)
  end

  it "routes GET preview" do
    expect(get: "#{base}/#{key}/preview").to route_to(controller: ctrl, action: "preview", customer_id: cid, key: key)
  end
end
