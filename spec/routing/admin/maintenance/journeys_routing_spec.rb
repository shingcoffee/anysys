# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin maintenance journey routes", type: :routing do
  let(:cid) { "12345678" }
  let(:helpers) { Rails.application.routes.url_helpers }

  it "routes the journeys index as a maintenance sibling of entities" do
    expect(get: "/#{cid}/admin/maintenance/journeys").to route_to(
      controller: "admin/maintenance/journeys", action: "index", customer_id: cid
    )
    expect(helpers.admin_maintenance_journeys_path(cid)).to eq("/#{cid}/admin/maintenance/journeys")
  end

  it "keeps the builder helpers on the same names" do
    expect(get: "/#{cid}/admin/maintenance/journeys/new").to route_to(
      controller: "admin/maintenance/journeys", action: "new", customer_id: cid
    )
    expect(post: "/#{cid}/admin/maintenance/journeys").to route_to(
      controller: "admin/maintenance/journeys", action: "create", customer_id: cid
    )
    expect(get: "/#{cid}/admin/maintenance/journeys/9/edit").to route_to(
      controller: "admin/maintenance/journeys", action: "edit", customer_id: cid, id: "9"
    )
    expect(patch: "/#{cid}/admin/maintenance/journeys/9").to route_to(
      controller: "admin/maintenance/journeys", action: "update", customer_id: cid, id: "9"
    )
    expect(delete: "/#{cid}/admin/maintenance/journeys/9").to route_to(
      controller: "admin/maintenance/journeys", action: "destroy", customer_id: cid, id: "9"
    )
    expect(helpers.new_admin_maintenance_journey_path(cid)).to eq("/#{cid}/admin/maintenance/journeys/new")
    expect(helpers.edit_admin_maintenance_journey_path(cid, 9)).to eq("/#{cid}/admin/maintenance/journeys/9/edit")
  end

  it "nests generate, launch, and copy on the journeys resource" do
    expect(get: "/#{cid}/admin/maintenance/journeys/generate").to route_to(
      controller: "admin/maintenance/journey_generations", action: "new", customer_id: cid
    )
    expect(post: "/#{cid}/admin/maintenance/journeys/generate").to route_to(
      controller: "admin/maintenance/journey_generations", action: "create", customer_id: cid
    )
    expect(post: "/#{cid}/admin/maintenance/journeys/9/launch").to route_to(
      controller: "admin/maintenance/journey_launches", action: "create", customer_id: cid, journey_id: "9"
    )
    expect(delete: "/#{cid}/admin/maintenance/journeys/9/launch").to route_to(
      controller: "admin/maintenance/journey_launches", action: "destroy", customer_id: cid, journey_id: "9"
    )
    expect(post: "/#{cid}/admin/maintenance/journeys/9/copy").to route_to(
      controller: "admin/maintenance/journey_copies", action: "create", customer_id: cid, journey_id: "9"
    )
    expect(helpers.generate_admin_maintenance_journeys_path(cid)).to eq("/#{cid}/admin/maintenance/journeys/generate")
    expect(helpers.admin_maintenance_journey_launch_path(cid, 9)).to eq("/#{cid}/admin/maintenance/journeys/9/launch")
    expect(helpers.admin_maintenance_journey_copy_path(cid, 9)).to eq("/#{cid}/admin/maintenance/journeys/9/copy")
  end

  it "does not expose a show action or remount journeys under platform" do
    expect(get: "/#{cid}/admin/maintenance/journeys/9").not_to be_routable
    expect(get: "/#{cid}/admin/maintenance/platform/journeys").not_to be_routable
  end
end
