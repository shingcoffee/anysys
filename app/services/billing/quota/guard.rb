# frozen_string_literal: true

module Billing
  class Quota
    module Guard
      Result = Struct.new(:allowed, :item_key, :limit, :label, :period, keyword_init: true) do
        def allowed? = allowed
        def message
          key = period == "monthly" ? "limit_reached_monthly" : "limit_reached"
          I18n.t("comp_billing.quota.#{key}", limit: limit, label: label)
        end
      end

      def self.check(customer:, item_key:, by: 1)
        q = Billing::Quota.for(customer)
        item = Billing::CountableItem.find_by(key: item_key.to_s)
        definition = Billing::Countable::Registry.find(item_key)
        allowed = definition ? q.allow?(item_key, by: by) : true
        Result.new(allowed: allowed, item_key: item_key.to_s,
                   limit: q.limit(item_key),
                   label: (definition&.default_label || item&.label),
                   period: definition&.period)
      end

      # One write that spends several quotas (a member is also a user).
      def self.check_all(customer:, item_keys:)
        results = item_keys.map { |key| check(customer: customer, item_key: key) }
        results.find { |result| !result.allowed? } || results.last
      end

      # Callers that refuse by raising pick their own module's error class.
      def self.check!(customer:, item_key:, error:)
        check(customer: customer, item_key: item_key).tap do |guard|
          raise error, guard.message unless guard.allowed?
        end
      end
    end
  end
end
