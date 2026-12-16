# frozen_string_literal: true

require "nokogiri"
require "openssl"
require "digest"

module Payments
  module Gateways
    class WechatPay
      # APIv2 XML + MD5/HMAC-SHA256 (接口规则 https://pay.weixin.qq.com/doc/v2/merchant/4011986748).
      # Hand-rolled: periodic deduction exists only on APIv2 and keys are per-tenant, so no gem covers it.
      module ProtocolV2
        MAX_XML_BYTES = 64.kilobytes

        module_function

        def sign(params, key, sign_type: "MD5")
          string_sign_temp = "#{canonical_string(params)}&key=#{key}"
          case sign_type.to_s
          when "HMAC-SHA256"
            OpenSSL::HMAC.hexdigest("SHA256", key.to_s, string_sign_temp).upcase
          else
            Digest::MD5.hexdigest(string_sign_temp).upcase
          end
        end

        def signed?(params, key)
          hash = stringify(params)
          computed = sign(hash, key, sign_type: hash["sign_type"].presence || "MD5")
          ActiveSupport::SecurityUtils.secure_compare(computed, hash["sign"].to_s)
        end

        def to_xml(params)
          inner = stringify(params).map { |name, value|
            "<#{name}><![CDATA[#{escape_cdata(value)}]]></#{name}>"
          }.join
          "<xml>#{inner}</xml>"
        end

        def xml?(body)
          body.to_s.lstrip.start_with?("<")
        end

        def parse(xml, error: Payments::Errors::SignatureInvalid)
          raw = xml.to_s
          raise error, "XML body too large" if raw.bytesize > MAX_XML_BYTES

          doc = Nokogiri::XML(raw) { |config| config.strict.nonet }
          raise error, "DTD is not allowed" if doc.internal_subset
          raise error, "XML root must be xml" unless doc.root&.name == "xml"

          doc.root.elements.each_with_object({}) { |node, acc| acc[node.name] = node.text }
        rescue Nokogiri::XML::SyntaxError
          raise error, "malformed XML"
        end

        def stringify(params)
          params.to_h.transform_keys(&:to_s).transform_values { |value| value.is_a?(String) ? value : value.to_s }
        end

        def canonical_string(params)
          stringify(params)
            .reject { |name, value| name == "sign" || value.nil? || value.empty? }
            .sort
            .map { |name, value| "#{name}=#{value}" }
            .join("&")
        end

        def escape_cdata(value)
          value.to_s.gsub("]]>", "]]]]><![CDATA[>")
        end
        private_class_method :stringify, :canonical_string, :escape_cdata
      end
    end
  end
end
