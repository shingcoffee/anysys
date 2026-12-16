# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::H5RedirectComponent, type: :component do
  let(:h5_url) { "https://wx.tenpay.com/cgi-bin/mmpayweb-bin/checkmweb?prepay_id=wx1" }

  def h5_payment(payload, provider: "wechat_pay")
    instance_double(Payments::Payment, provider: provider, prepay_payload: payload)
  end

  it "renders the H5 redirect section with Stimulus wiring" do
    render_inline(described_class.new(payment: h5_payment({ "h5_url" => h5_url })))

    section = page.find("section")
    expect(section["data-controller"]).to eq("payments--h5-redirect")
    expect(section["data-payments--h5-redirect-url-value"]).to eq(h5_url)
    expect(page).to have_link("Tap to continue", href: h5_url)
    expect(page).to have_text("Redirecting to your payment app")
  end

  it "renders nothing without an h5 url" do
    render_inline(described_class.new(payment: h5_payment({})))

    expect(page).not_to have_css("section")
  end

  it "renders nothing for a url outside the gateway's checkout hosts" do
    render_inline(described_class.new(payment: h5_payment({ "h5_url" => "https://psp.example/h5/abc" })))

    expect(page).not_to have_css("section")
  end
end
