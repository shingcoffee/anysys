# frozen_string_literal: true

require "base64"
require "openssl"

module Payments
  module Gateways
    class WechatPay
      # APIv3 notification authentication: platform-certificate RSA signatures
      # (with certificate rotation) and AEAD_AES_256_GCM encrypted resources.
      module NotificationCrypto
        GCM_TAG_LENGTH = 16
        REFRESH_COOLDOWN = 5.minutes

        # Routing probe: public-key work only. network: false reads cached
        # platform certificates without contacting WeChat.
        def signed_by_platform?(headers, body, network:)
          verify_platform_signature!(headers, body, network: network)
          true
        rescue Payments::Errors::SignatureInvalid, Payments::Errors::CredentialsMissing
          false
        end

        # Routing probe for an already-authenticated body: this merchant's id
        # when its APIv3 key decrypts the resource, else nil.
        def resource_owner_id(payload)
          decrypt_resource(payload)
          account.merchant_id.to_s
        rescue Payments::Errors::SignatureInvalid, Payments::Errors::CredentialsMissing
          nil
        end

        private

        def verify_platform_signature!(headers, body, network: true)
          signature, timestamp, nonce = %w[Signature Timestamp Nonce].map { |name| self.class.signature_header(headers, name) }
          raise Payments::Errors::SignatureInvalid, "missing signature headers" unless signature && timestamp && nonce
          unless self.class.fresh_timestamp?(timestamp)
            raise Payments::Errors::SignatureInvalid, "notification timestamp out of window"
          end

          public_key = resolve_platform_key(self.class.signature_serial(headers), network: network)
          verify_rsa_signature!(key: public_key, signature: Base64.decode64(signature.to_s),
                                message: "#{timestamp}\n#{nonce}\n#{body}\n")
        end

        # Platform-certificate rotation. WeChat signs each notification with one of
        # its platform certs and names it in the Wechatpay-Serial header; those certs
        # rotate. Rather than break verification until an admin re-uploads a key, we
        # resolve the cert for the header's serial from WeChat's own /v3/certificates
        # endpoint (auto-fetched, cached), and fall back to the admin-stored
        # platform_public_key_pem for bootstrap / when the fetch is unavailable.
        def resolve_platform_key(serial, network: true)
          if serial.present?
            pem = network ? platform_certs[serial] || refreshed_platform_certs[serial] : cached_platform_certs[serial]
            return public_key_from(pem) if pem.present?
          end

          stored = account.credential(:platform_public_key_pem)
          return public_key_from(stored) if stored.present?

          raise Payments::Errors::SignatureInvalid, "no platform certificate for serial #{serial.inspect}"
        end

        # Unknown serials force a re-download, but at most once per cooldown window
        # per merchant — an unauthenticated caller spraying bogus serials must not
        # be able to make us hammer WeChat's /v3/certificates endpoint.
        def refreshed_platform_certs
          cooldown_key = "#{platform_certs_cache_key}/refresh_cooldown"
          return {} if Rails.cache.exist?(cooldown_key)

          Rails.cache.write(cooldown_key, true, expires_in: REFRESH_COOLDOWN)
          platform_certs(refresh: true)
        end

        # { serial_no => certificate PEM }. Cached per merchant (12h); refresh: true
        # forces a re-download (used when a notification names a serial we have not
        # seen yet — i.e. WeChat just rotated).
        def platform_certs(refresh: false)
          if refresh
            @platform_certs = download_platform_certs
            Rails.cache.write(platform_certs_cache_key, @platform_certs, expires_in: 12.hours)
            return @platform_certs
          end
          @platform_certs ||=
            Rails.cache.fetch(platform_certs_cache_key, expires_in: 12.hours) { download_platform_certs }
        end

        def cached_platform_certs
          certs = @platform_certs || Rails.cache.read(platform_certs_cache_key)
          certs.is_a?(Hash) ? certs : {}
        end

        def platform_certs_cache_key = "payments/wechat/platform_certs/#{account.merchant_id}"

        # GET /v3/certificates returns each current platform cert AEAD-encrypted under
        # the merchant's APIv3 key (same envelope as a notification resource), so we
        # decrypt with gcm_decrypt. Trust is anchored on TLS + APIv3-key possession
        # for the bootstrap fetch (WeChat's documented approach). Returns {} on any
        # gateway error so the caller can fall back to the stored key.
        def download_platform_certs
          entries = v3_get("/v3/certificates")["data"]
          return {} unless entries.is_a?(Array)

          entries.each_with_object({}) do |entry, acc|
            next unless entry.is_a?(Hash)

            serial = entry["serial_no"]
            enc    = entry["encrypt_certificate"]
            next if serial.blank? || !enc.is_a?(Hash)

            acc[serial] = gcm_decrypt(enc, account.credential(:api_key_v3).to_s)
          end
        rescue Payments::Errors::Error
          {}
        end

        # Accept both a full X.509 certificate PEM (from /v3/certificates) and a bare
        # public-key PEM (the admin-stored fallback).
        def public_key_from(pem)
          s = pem.to_s
          key = s.include?("BEGIN CERTIFICATE") ? OpenSSL::X509::Certificate.new(s).public_key : rsa_key(s)
          raise Payments::Errors::CredentialsMissing, "WeChat platform key must be RSA" unless key.is_a?(OpenSSL::PKey::RSA)

          key
        rescue OpenSSL::OpenSSLError, ArgumentError
          raise Payments::Errors::CredentialsMissing, "invalid WeChat platform key configuration"
        end

        # APIv3 delivers the actual event object (out_trade_no, transaction_id,
        # trade_state, …) AES-256-GCM-encrypted inside resource.ciphertext,
        # keyed by the merchant's APIv3 key. Decrypt it (tag = last 16 bytes of
        # the base64 ciphertext, IV = resource.nonce, AAD = associated_data)
        # and merge the fields into "resource" so consumers read them uniformly.
        # Plaintext resources (sandbox/test bodies) pass through untouched.
        #
        # The decrypted mchid must match this account — the AEAD tag proves the
        # content was encrypted under THIS merchant's key, so a mismatch means
        # a mis-routed or forged notification.
        def decrypt_resource(payload)
          resource = payload["resource"]
          return payload unless resource.is_a?(Hash) && resource["ciphertext"].present?

          algorithm = resource["algorithm"].presence || "AEAD_AES_256_GCM"
          unless algorithm == "AEAD_AES_256_GCM"
            raise Payments::Errors::SignatureInvalid, "unsupported resource algorithm #{algorithm}"
          end

          api_key = account.credential(:api_key_v3).to_s
          raise Payments::Errors::CredentialsMissing, "APIv3 key not configured" if api_key.empty?

          decrypted = self.class.parse_notification(gcm_decrypt(resource, api_key))
          self.class.notification_hash(decrypted["amount"])
          mchid = self.class.notification_id(decrypted["mchid"])
          if mchid.present? && mchid != account.merchant_id.to_s
            raise Payments::Errors::SignatureInvalid, "decrypted resource mchid does not match account"
          end

          payload.merge("resource" => resource.merge(decrypted))
        end

        def gcm_decrypt(resource, api_key)
          unless api_key.bytesize == 32
            raise Payments::Errors::CredentialsMissing, "WeChat APIv3 key must contain 32 bytes"
          end
          raw = Base64.strict_decode64(resource["ciphertext"].to_s)
          ciphertext = raw[0...-GCM_TAG_LENGTH].to_s
          auth_tag   = raw[-GCM_TAG_LENGTH..].to_s

          cipher = OpenSSL::Cipher.new("aes-256-gcm").decrypt
          cipher.key       = api_key
          cipher.iv        = resource["nonce"].to_s
          cipher.auth_tag  = auth_tag
          cipher.auth_data = resource["associated_data"].to_s
          cipher.update(ciphertext) + cipher.final
        rescue OpenSSL::Cipher::CipherError, ArgumentError => e
          raise Payments::Errors::SignatureInvalid, "resource decryption failed (#{e.class})"
        end
      end
    end
  end
end
