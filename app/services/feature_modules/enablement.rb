# frozen_string_literal: true

module FeatureModules
  # A customer's feature-module switches, read from AppCache so per-request
  # checks (Module.enabled?, Authentication::Settings, the sidebar menu,
  # HostIntegration) stop querying on every request. The module catalog is
  # cached under the platform prefix (expired by FeatureModules::Module) and
  # each customer's assignments under that customer's prefix (expired by
  # FeatureModules::CustomerAssignment).
  #
  #   enablement = FeatureModules::Enablement.for(customer_id)
  #   enablement.enabled?("payment")
  #   enablement.assignment("authentication")&.configuration
  class Enablement
    CACHE_KEY = "feature_modules"

    Assignment = Data.define(:active, :configuration) do
      def active? = active
    end

    def self.for(customer_id)
      new(customer_id)
    end

    def self.expire_catalog
      AppCache.platform.expire(CACHE_KEY)
    end

    def self.expire_customer(customer_id)
      AppCache.customer(customer_id).expire(CACHE_KEY) if customer_id.present?
    end

    def initialize(customer_id)
      @customer_id = customer_id.presence
    end

    # Same rule as Module.enabled_for_customer: the module is active on the
    # platform and the customer's assignment is active.
    def enabled?(key)
      enabled_keys.include?(key.to_s)
    end

    def enabled_keys
      @enabled_keys ||= catalog.filter_map { |key, mod| key if mod["active"] && assigned?(mod) }
    end

    # Same rule as Module.available_for_customer: enabled, or required and
    # active on the platform.
    def available_keys
      @available_keys ||= catalog.filter_map { |key, mod| key if mod["active"] && (mod["required"] || assigned?(mod)) }
    end

    # The customer's assignment for +key+ whatever the module's platform
    # status, or nil when the customer has none.
    def assignment(key)
      row = assignments[catalog.dig(key.to_s, "id")]
      Assignment.new(active: row["active"], configuration: row["configuration"]) if row
    end

    private

    def assigned?(mod)
      assignments.dig(mod["id"], "active") == true
    end

    def catalog
      @catalog ||= AppCache.platform.fetch(CACHE_KEY) do
        FeatureModules::Module.pluck(:id, :key, :status, :required).to_h do |id, key, status, required|
          [key, { "id" => id, "active" => status == "active", "required" => required == true }]
        end
      end
    end

    def assignments
      return {} unless @customer_id

      @assignments ||= AppCache.customer(@customer_id).fetch(CACHE_KEY) do
        FeatureModules::CustomerAssignment.where(customer_id: @customer_id).to_h do |row|
          [row.feature_module_id, { "active" => row.active?, "configuration" => row.configuration_json || {} }]
        end
      end
    end
  end
end
