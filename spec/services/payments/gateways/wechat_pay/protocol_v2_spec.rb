# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Gateways::WechatPay::ProtocolV2 do
  # Worked example from WeChat Pay V2 安全规范 / 接口规则 (4011986748).
  let(:example_params) do
    {
      "appid" => "wxd930ea5d5a258f4f",
      "mch_id" => "10000100",
      "device_info" => "1000",
      "body" => "test",
      "nonce_str" => "ibuaiVcKdpRxkhJA"
    }
  end
  let(:example_key) { "192006250b4c09247ec02edce69f6a2d" }

  describe ".sign" do
    it "matches the documented MD5 example" do
      expect(described_class.sign(example_params, example_key)).to eq("9A0A8659F005D6984697E2CA0A9CF3B7")
    end

    it "matches the documented HMAC-SHA256 example" do
      expect(described_class.sign(example_params, example_key, sign_type: "HMAC-SHA256"))
        .to eq("6A9AE1657590FD6257D693A078E1C3E4BB6BA4DC30B23E0EE2496E54170DACD6")
    end

    it "drops sign and empty values before signing" do
      signed = described_class.sign(example_params.merge("sign" => "IGNORE", "attach" => "", "detail" => nil), example_key)
      expect(signed).to eq(described_class.sign(example_params, example_key))
    end
  end

  describe ".signed?" do
    it "returns true for a matching MD5 sign" do
      params = example_params.merge("sign" => "9A0A8659F005D6984697E2CA0A9CF3B7")
      expect(described_class.signed?(params, example_key)).to be(true)
    end

    it "returns false for a mismatched sign" do
      params = example_params.merge("sign" => "DEADBEEFDEADBEEFDEADBEEFDEADBEEF")
      expect(described_class.signed?(params, example_key)).to be(false)
    end
  end

  describe ".to_xml" do
    it "wraps values in CDATA and splits on ]]>" do
      xml = described_class.to_xml("body" => "foo]]>bar")
      expect(xml).to eq("<xml><body><![CDATA[foo]]]]><![CDATA[>bar]]></body></xml>")
    end
  end

  describe ".xml?" do
    it "detects a leading XML tag after whitespace" do
      expect(described_class.xml?("  \n<xml></xml>")).to be(true)
      expect(described_class.xml?('{"id":"1"}')).to be(false)
    end
  end

  describe ".parse" do
    it "returns a flat hash of xml children" do
      expect(described_class.parse("<xml><mch_id>10000100</mch_id><return_code>SUCCESS</return_code></xml>"))
        .to eq("mch_id" => "10000100", "return_code" => "SUCCESS")
    end

    it "rejects a DTD / XXE payload" do
      xml = <<~XML
        <?xml version="1.0"?>
        <!DOCTYPE foo [<!ENTITY xxe SYSTEM "file:///etc/passwd">]>
        <xml><mch_id>&xxe;</mch_id></xml>
      XML
      expect { described_class.parse(xml) }.to raise_error(Payments::Errors::SignatureInvalid)
    end

    it "rejects an oversized body" do
      xml = "<xml><a>#{'x' * (described_class::MAX_XML_BYTES + 1)}</a></xml>"
      expect { described_class.parse(xml) }.to raise_error(Payments::Errors::SignatureInvalid, /too large/)
    end

    it "rejects a wrong root element" do
      expect { described_class.parse("<root><mch_id>1</mch_id></root>") }
        .to raise_error(Payments::Errors::SignatureInvalid, /root/)
    end

    it "rejects malformed XML" do
      expect { described_class.parse("<xml><mch_id>1</mch_id>") }
        .to raise_error(Payments::Errors::SignatureInvalid, /malformed XML/)
    end
  end
end
