# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::QrSvg do
  describe ".render" do
    it "renders a scalable inline svg" do
      svg = described_class.render("weixin://wxpay/bizpayurl?pr=abc")

      expect(svg).to be_html_safe
      expect(svg).to match(/<svg[^>]*\sviewBox="0 0 \d+ \d+"/)
    end

    it "renders nothing without a code url" do
      expect(described_class.render(nil)).to eq("")
    end
  end
end
