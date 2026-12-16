# frozen_string_literal: true

require "rails_helper"

RSpec.describe ModuleTabsContributor do
  let(:customer) { Customer.create!(id: 12345678, name: "T", industry: "technology") }
  let(:context)  { DashboardContext.new(current_user: nil, current_customer: customer, current_menu_item: :users, request_path: "/") }

  def contribute
    described_class.new(context).contribute
  end

  def nodes_for(menu_item)
    contribute.select { |node| node.menu_item == menu_item }
  end

  it "contributes nothing without a customer" do
    blank = DashboardContext.new(current_user: nil, current_customer: nil, current_menu_item: :users, request_path: "/")
    expect(described_class.new(blank).contribute).to eq([])
  end

  it "contributes no Payments, Communication, or Website entries until those modules are enabled" do
    expect(contribute.map(&:menu_item).uniq).to eq(%i[users])
  end

  it "lists the Users tab's record entries directly, with icons" do
    enable_module!("authentication", customer)

    nodes = nodes_for(:users)
    expect(nodes.map(&:key)).to eq(%w[users.authentication.users users.authentication.events])
    expect(nodes.map(&:path)).to eq(["/#{customer.id}/admin/modules/authentication/users",
                                     "/#{customer.id}/admin/modules/authentication/events"])
    expect(nodes).to all(have_attributes(icon: be_present))
  end

  it "lists the Payments tab's record entries directly" do
    enable_module!("payment", customer)

    expect(nodes_for(:payments).map(&:key)).to eq(%w[payments.payment.transactions payments.payment.subscriptions
                                                     payments.payment.reconciliations payments.payment.disputes])
  end

  it "lists the Website tab's pages directly" do
    enable_module!("website", customer)

    expect(nodes_for(:website_pages).map(&:path)).to eq(["/#{customer.id}/admin/modules/website"])
  end

  it "groups Communication entries under one tinted section per enabled module, email first" do
    %w[sms email].each { |key| enable_module!(key, customer) }

    groups = nodes_for(:communication)
    expect(groups.map(&:key)).to eq(%w[communication.email communication.sms])
    expect(groups).to all(have_attributes(section_root: true, link?: false))
    expect(groups.map(&:tone)).to eq(%w[email sms])
    expect(groups.first.children.map(&:label)).to include(I18n.t("feature_modules.email.entries.send_activities"))
    expect(groups.last.children.map(&:path)).to include("/#{customer.id}/admin/modules/sms/campaigns")
  end

  it "keeps a Communication section even when only one of its modules is enabled" do
    enable_module!("sms", customer)

    expect(nodes_for(:communication).map(&:key)).to eq(%w[communication.sms])
  end

  it "keeps settings, how-to guides, and settings-only modules out of the record tabs" do
    %w[authentication email sms payment website captcha ai_assistant].each { |key| enable_module!(key, customer) }

    paths = contribute.flat_map { |node| [node, *node.children] }.filter_map(&:path)
    expect(paths).to all(start_with("/#{customer.id}/admin/modules/"))
    expect(paths.grep(/howto|daily_cap|template_tokens/)).to be_empty
    expect(contribute.map(&:menu_item).uniq).to match_array(%i[users payments communication website_pages])
  end
end
