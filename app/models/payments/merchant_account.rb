# frozen_string_literal: true

module Payments
  # Per-(customer, provider, mode) credential row. Customer-selectable: setting
  # `status = "active"` is what marks a gateway as enabled for the tenant. The
  # checkout flow filters by status: "active", so toggling this off is also
  # how the customer disables a gateway without losing its credentials.
  #
  # Vendor-specific credential fields live in the encrypted `credentials` JSON
  # blob — what each gateway needs is declared by its
  # Payments::Gateways::<Vendor>.credential_fields list.
  class MerchantAccount < ApplicationRecord
    include JsonSerializable
    include TenantScoped

    self.table_name = "payment_merchant_accounts"

    encrypts :credentials
    json_attribute :credentials, default: {}

    MODES    = %w[sandbox production].freeze
    STATUSES = %w[active disabled].freeze
    PLACEHOLDER_PREFIX = "unset-"

    validates :provider,    presence: true,
                            inclusion: { in: ->(_) { Payments::Gateways.keys.map(&:to_s) } }
    validates :mode,        presence: true, inclusion: { in: MODES }
    validates :merchant_id, presence: true
    validates :status,      inclusion: { in: STATUSES }
    validates :customer_id, presence: true
    validates :mode, uniqueness: { scope: %i[customer_id provider] }
    # Matches idx_payment_accounts_on_prov_mch. Without this, assigning another
    # tenant's (or the sibling sandbox/production row's) merchant_id raises
    # RecordNotUnique and 500s the Settings save instead of a 422.
    validates :merchant_id, uniqueness: { scope: :provider }
    validate :notify_url_override_is_public_https, if: -> { notify_url_override.present? }

    scope :active, -> { where(status: "active") }

    # The unique stand-in merchant_id the provisioner seeds until the customer
    # enters the real one.
    def self.placeholder_merchant_id(provider:, mode:, customer_id:)
      "#{PLACEHOLDER_PREFIX}#{provider}-#{mode}-#{customer_id}"
    end

    def enabled? = status == "active"

    def placeholder_merchant_id?
      merchant_id == self.class.placeholder_merchant_id(provider: provider, mode: mode, customer_id: customer_id)
    end

    # A gateway is "configured" when it is enabled, has a real (non-placeholder)
    # merchant_id, and every non-optional credential field declared by its gateway
    # class has a stored value. Used to decide default-gateway / checkout eligibility.
    def configured?
      return false unless enabled?
      return false if merchant_id.blank? || merchant_id.to_s.start_with?(PLACEHOLDER_PREFIX)

      gateway = Payments::Gateways.find(provider)
      return false unless gateway

      gateway.credential_fields.reject { |f| f[:optional] }.all? { |f| credential(f[:name]).present? }
    end

    # Display-only: a real merchant_id and every declared credential (optional
    # ones included) are stored, whether or not the account is enabled.
    def credentials_saved?
      gateway = Payments::Gateways.find(provider)
      return false unless gateway && merchant_id.present? && !placeholder_merchant_id?

      gateway.credential_fields.all? { |field| credential(field[:name]).present? }
    end

    def gateway_class
      Payments::Gateways.for(provider)
    end

    # Per-merchant default currency shown in the Settings UI. Stored in the
    # encrypted credentials blob (NOT a typed column — AGENTS.md forbids typed
    # columns on payment_merchant_accounts), falling back to the gateway's first
    # supported currency.
    def default_currency
      credential(:default_currency).presence ||
        (Payments::Gateways.find(provider)&.supported_currencies || ["cny"]).first
    end

    # Read a vendor-specific credential out of the encrypted JSON blob.
    def credential(key)
      credentials_json[key.to_s]
    end

    # Replace one or more vendor-specific credentials, merging into whatever
    # is already stored. Pass nil/empty to keep the existing value (used by the
    # form so blank submissions don't clobber encrypted secrets).
    def write_credentials(hash)
      merged = credentials_json.merge(hash.transform_keys(&:to_s)) do |_, old, new_val|
        new_val.nil? || (new_val.respond_to?(:empty?) && new_val.empty?) ? old : new_val
      end
      self.credentials_json = merged
    end

    private

    def notify_url_override_is_public_https
      errors.add(:notify_url_override, :public_https) unless Payments::NotifyUrl.acceptable?(notify_url_override)
    end
  end
end
