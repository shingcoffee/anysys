# frozen_string_literal: true

require "rails_helper"

RSpec.describe "support routing", type: :routing do
  let(:cid) { "10000001" }
  let(:tid) { "9" }

  describe "tenant admin tickets" do
    let(:base) { "/#{cid}/admin/support_tickets" }

    it "routes GET index" do
      expect(get: base).to route_to(
        controller: "admin/support_tickets", action: "index", customer_id: cid
      )
    end

    it "routes POST create" do
      expect(post: base).to route_to(
        controller: "admin/support_tickets", action: "create", customer_id: cid
      )
    end

    it "routes GET show" do
      expect(get: "#{base}/#{tid}").to route_to(
        controller: "admin/support_tickets", action: "show", customer_id: cid, id: tid
      )
    end

    it "routes POST messages" do
      expect(post: "#{base}/#{tid}/messages").to route_to(
        controller: "admin/support_ticket_messages",
        action: "create",
        customer_id: cid,
        support_ticket_id: tid
      )
    end

    it "routes POST closure" do
      expect(post: "#{base}/#{tid}/closure").to route_to(
        controller: "admin/support_ticket_closures",
        action: "create",
        customer_id: cid,
        support_ticket_id: tid
      )
    end

    it "routes GET attachment" do
      expect(get: "#{base}/#{tid}/attachments/3/4").to route_to(
        controller: "admin/support_ticket_attachments",
        action: "show",
        customer_id: cid,
        support_ticket_id: tid,
        article_id: "3",
        id: "4"
      )
    end

    it "exposes the contract helper names" do
      expect(admin_support_tickets_path(cid)).to eq(base)
      expect(admin_support_ticket_path(cid, tid)).to eq("#{base}/#{tid}")
      expect(admin_support_ticket_messages_path(cid, tid)).to eq("#{base}/#{tid}/messages")
      expect(admin_support_ticket_closure_path(cid, tid)).to eq("#{base}/#{tid}/closure")
      expect(admin_support_ticket_attachment_path(cid, tid, 3, 4)).to eq("#{base}/#{tid}/attachments/3/4")
    end
  end

  describe "platform support desk" do
    let(:platform_cid) { "81721200" }
    let(:base) { "/#{platform_cid}/admin/maintenance/platform/support_desk" }
    let(:ctrl) { "admin/maintenance/platform/support_desks" }

    it "routes GET show" do
      expect(get: base).to route_to(controller: ctrl, action: "show", customer_id: platform_cid)
    end

    it "routes GET edit" do
      expect(get: "#{base}/edit").to route_to(controller: ctrl, action: "edit", customer_id: platform_cid)
    end

    it "routes PATCH update" do
      expect(patch: base).to route_to(controller: ctrl, action: "update", customer_id: platform_cid)
    end

    it "routes POST test_connection" do
      expect(post: "#{base}/test_connection").to route_to(
        controller: ctrl, action: "test_connection", customer_id: platform_cid
      )
    end

    it "routes POST install_webhook" do
      expect(post: "#{base}/install_webhook").to route_to(
        controller: ctrl, action: "install_webhook", customer_id: platform_cid
      )
    end

    it "exposes the contract helper names" do
      expect(admin_maintenance_platform_support_desk_path(platform_cid)).to eq(base)
      expect(edit_admin_maintenance_platform_support_desk_path(platform_cid)).to eq("#{base}/edit")
      expect(test_connection_admin_maintenance_platform_support_desk_path(platform_cid))
        .to eq("#{base}/test_connection")
      expect(install_webhook_admin_maintenance_platform_support_desk_path(platform_cid))
        .to eq("#{base}/install_webhook")
    end

    it "does not keep the retired platform ticket inbox" do
      expect(get: "/#{platform_cid}/admin/maintenance/platform/support_tickets").not_to be_routable
    end
  end

  describe "public Zammad webhook" do
    it "routes POST create outside the tenant scope" do
      expect(post: "/support/webhooks/zammad").to route_to(
        controller: "support/zammad_webhooks", action: "create"
      )
    end

    it "exposes the contract helper name" do
      expect(support_zammad_webhook_path).to eq("/support/webhooks/zammad")
    end
  end
end
