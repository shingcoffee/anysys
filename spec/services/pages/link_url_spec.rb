# frozen_string_literal: true

require "rails_helper"

RSpec.describe Pages::LinkUrl do
  describe ".safe?" do
    [
      "https://example.com/path?q=1#top",
      "http://example.com",
      "HTTPS://EXAMPLE.COM",
      "mailto:help@example.com",
      "tel:+15551234567",
      "/81721200/page/abc",
      "relative/path",
      "?step=2",
      "#section",
      "//cdn.example.com/file"
    ].each do |url|
      it("allows #{url.inspect}") { expect(described_class.safe?(url)).to be(true) }
    end

    [
      "javascript:alert(document.domain)",
      "JaVaScRiPt:alert(1)",
      "  javascript:alert(1)",
      "java\tscript:alert(1)",
      "java\nscript:alert(1)",
      "\u0001javascript:alert(1)",
      "data:text/html,<script>alert(1)</script>",
      "vbscript:msgbox(1)",
      "file:///etc/passwd",
      "\\\\evil.example.com",
      "::",
      "https://ex ample.com/",
      "",
      nil
    ].each do |url|
      it("rejects #{url.inspect}") { expect(described_class.safe?(url)).to be(false) }
    end
  end

  describe ".sanitize" do
    it "returns a safe URL stripped of surrounding whitespace" do
      expect(described_class.sanitize(" https://example.com ")).to eq("https://example.com")
    end

    it "falls back to # for an unsafe URL" do
      expect(described_class.sanitize("javascript:alert(1)")).to eq("#")
    end
  end
end
