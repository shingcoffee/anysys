# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Admin::PaymentCollectionBannerComponent, type: :component do
  let(:invoice) { double(status: "open", settlement_review_code: nil) }
  let(:next_attempt_at) { Time.zone.local(2026, 10, 28, 9, 0) }

  def build_banner(**overrides)
    described_class.new(invoice: invoice, collection: {}, collection_state: "ready", stripe_recovery: false,
                        recovery_data: {}, **overrides)
  end

  def render_banner(**overrides)
    render_inline build_banner(**overrides)
  end

  it "does not render a settled paid invoice without a settlement review" do
    invoice = double(status: "paid", settlement_review_code: nil)
    component = build_banner(invoice: invoice, collection_state: "settled")
    expect(component.render?).to be(false)
    render_inline component
    expect(page).not_to have_css("section")
  end

  it "renders a paid invoice that still needs settlement review" do
    invoice = double(status: "paid", settlement_review_code: "duplicate_capture")
    render_banner(invoice: invoice, collection_state: "settled")
    expect(page).to have_css("section[aria-label='#{I18n.t("comp_billing.collection.heading")}']")
    expect(page).not_to have_css("header.card-header")
    expect(page).to have_text("Payment has been recorded, but its subscription effect requires platform review.")
    expect(page).not_to have_text("Authorized collection mode")
    expect(page).not_to have_text("Recorded collection mode")
    expect(page).not_to have_text("Failed collection attempts")
  end

  it "shows the next attempt on an open invoice without duplicating pay actions" do
    render_banner(collection: { next_attempt_at: next_attempt_at })
    expect(page).to have_text("Next scheduled attempt")
    expect(page).to have_text("October 28, 2026")
    expect(page).not_to have_button("Pay invoice")
    expect(page).not_to have_button("Complete payment authentication")
    expect(page).not_to have_text("Authorized collection mode")
  end

  it "mounts Stripe recovery on an uncollectible invoice without operator plumbing" do
    invoice = double(status: "uncollectible", settlement_review_code: nil)
    render_banner(
      invoice: invoice,
      collection_state: "requires_action",
      stripe_recovery: true,
      recovery_data: { controller: "payments--stripe-card", "payments--stripe-card-client-secret-value" => "pi_secret" }
    )
    expect(page).to have_button("Complete payment authentication")
    expect(page).to have_css('[data-payments--stripe-card-client-secret-value="pi_secret"]')
    expect(page).not_to have_button("Pay invoice")
    expect(page).not_to have_text("Authorized collection mode")
    expect(page).not_to have_text("Recorded collection mode")
    expect(page).not_to have_text("Failed collection attempts")
  end
end
