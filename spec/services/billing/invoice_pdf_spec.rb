# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::InvoicePdf do
  let(:customer) { create(:customer, name: "Acme Ltd") }
  let(:subscription) { create(:billing_subscription, customer: customer, currency: "USD") }
  let(:invoice) do
    create(:billing_invoice, customer: customer, subscription: subscription, number: "INV-PDF-001", currency: "USD",
           subtotal_cents: 12_000, discount_cents: 2_000, tax_cents: 500, total_cents: 10_500)
  end

  # Prawn writes kerned Helvetica text as hex chunks inside TJ arrays.
  def pdf_text(bytes)
    bytes.scan(/\[(.*?)\]\s*TJ/m).map do |(chunks)|
      chunks.scan(/<(\h*)>/).map { |(hex)| [hex].pack("H*").force_encoding("Windows-1252").encode("UTF-8") }.join
    end.join("\n")
  end

  def money(cents) = I18n.t("comp_billing.money", amount: Billing::CurrencyResolver.format(cents, "USD"), currency: "USD")

  before do
    create(:billing_invoice_line_item, customer: customer, invoice: invoice, description: "Pro plan seats",
           quantity: 2, unit_amount_cents: 6_000, amount_cents: 12_000)
    create(:billing_invoice_line_item, :discount, customer: customer, invoice: invoice, description: "Coupon SAVE20")
  end

  it "renders the invoice header, facts, line items and totals as a PDF" do
    bytes = described_class.new(invoice).render
    text = pdf_text(bytes)

    expect(bytes).to start_with("%PDF")
    expect(text).to include("Invoice INV-PDF-001", I18n.t("comp_billing.invoice_table.statuses.draft"), "Acme Ltd", "Billing period", "Due date")
    expect(text).to include("Pro plan seats", "Subscription", money(6_000), money(12_000))
    expect(text).to include("Coupon SAVE20", "Discount", "-#{money(2_000)}")
    expect(text).to include("Subtotal", "Tax", money(500), "Total", money(10_500))
  end

  it "omits zero discount and tax rows and states when there are no line items" do
    empty = create(:billing_invoice, customer: customer, subscription: subscription, currency: "USD", total_cents: 0)
    text = pdf_text(described_class.new(empty).render)

    expect(text).to include("Invoice (draft)", "No line items.", "Subtotal", "Total")
    expect(text).not_to include("Discount", "Tax")
  end

  it "names the file after the invoice number, falling back to the id for drafts" do
    expect(described_class.new(invoice).filename).to eq("INV-PDF-001.pdf")
    draft = create(:billing_invoice, customer: customer, subscription: subscription)
    expect(described_class.new(draft).filename).to eq("invoice-#{draft.id}.pdf")
  end

  it "replaces glyphs no font can draw instead of raising" do
    create(:billing_invoice_line_item, customer: customer, invoice: invoice, description: "Rocket \u{1F680} add-on")

    expect(pdf_text(described_class.new(invoice).render)).to include("Rocket ? add-on")
  end

  it "renders zh-CN labels through the CJK fallback font while keeping Latin text in Helvetica" do
    skip "CJK font is not installed" unless FlowchartRuntime::Document.cjk_font_path

    bytes = I18n.with_locale(:"zh-CN") { described_class.new(invoice).render }

    expect(bytes).to start_with("%PDF")
    expect(bytes).to include("/BaseFont /Helvetica")
    expect(bytes).to match(%r{/BaseFont /\w{6}\+\w+})
    expect(pdf_text(bytes)).to include("INV-PDF-001", "Pro plan seats")
  end
end
