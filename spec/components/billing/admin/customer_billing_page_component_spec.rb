# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Admin::CustomerBillingPageComponent, type: :component do
  def render_page(title:, **options)
    with_request_url("/12345678/admin/settings/billing/subscription") do
      render_inline(described_class.new(customer_id: 12345678, title: title, **options)) { "Body" }
    end
  end

  it "uses the settings page frame with a Billing breadcrumb and no in-page tabs" do
    render_page(title: "Plan", description: "Billing copy")
    expect(page).to have_css("h1", text: "Plan")
    expect(page).to have_text("Billing copy")
    expect(page).to have_link("Billing", href: "/12345678/admin/settings/billing/subscription")
    expect(page).to have_text("Body")
    expect(page).not_to have_css("[data-billing-tabs]")
    expect(page).not_to have_css("[data-tab-count]")
    expect(page).not_to have_css(".max-w-5xl")
  end

  it "keeps extra breadcrumbs after Billing" do
    render_page(
      title: "Invoice INV-19",
      breadcrumbs: [
        { label: "Invoices", path: "/12345678/admin/settings/billing/invoices" }
      ],
      actions: [{ label: "Back to invoices", path: "/12345678/admin/settings/billing/invoices" }]
    )
    expect(page).to have_link("Billing", href: "/12345678/admin/settings/billing/subscription")
    expect(page).to have_link("Invoices", href: "/12345678/admin/settings/billing/invoices")
    expect(page).to have_css("h1", text: "Invoice INV-19")
    expect(page).to have_link("Back to invoices")
    expect(page).not_to have_css("[data-billing-tabs]")
  end

  it "keeps settings_billing English and Simplified Chinese keys and interpolation variables in parity" do
    flatten = lambda do |value, prefix = nil|
      case value
      when Hash
        value.flat_map { |key, item| flatten.call(item, [prefix, key].compact.join(".")) }
      else
        [[prefix, value.to_s.scan(/%\{(\w+)\}/).flatten.sort]]
      end
    end
    english = YAML.safe_load_file(Rails.root.join("config/locales/settings_billing.en.yml")).fetch("en")
    chinese = YAML.safe_load_file(Rails.root.join("config/locales/settings_billing.zh-CN.yml")).fetch("zh-CN")
    expect(flatten.call(chinese).to_h).to eq(flatten.call(english).to_h)
  end
end
