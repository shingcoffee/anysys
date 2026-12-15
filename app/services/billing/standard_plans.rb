# frozen_string_literal: true

module Billing
  module StandardPlans
    # Keys are stable data. Built-in presentation is resolved at command time.
    # "page" and "entity" are not countable: only the home-site pricing cards
    # read them, so seeding and plan limits use #limits_for instead.
    CATALOG = [
      { code: "free", amount_usd: "0", amount_cny: "0", trial_days: 7,
        limits: { "user" => 3, "member" => 1, "payment" => 50, "email" => 500, "sms" => 50,
                  "ai_conversation" => 20, "domain" => 2, "website_page" => 10, "page" => 10, "entity" => 5 } },
      { code: "starter-monthly", amount_usd: "29", amount_cny: "299", trial_days: 0,
        limits: { "user" => 10, "member" => 5, "payment" => 500, "email" => 5_000, "sms" => 500,
                  "ai_conversation" => 100, "domain" => 10, "website_page" => 25, "page" => 50, "entity" => 25 } },
      { code: "pro-monthly", amount_usd: "99", amount_cny: "999", trial_days: 0,
        limits: { "user" => 50, "member" => 25, "payment" => 5_000, "email" => 50_000, "sms" => 5_000,
                  "ai_conversation" => 1_000, "domain" => 50, "website_page" => 200, "page" => 500, "entity" => 200 } },
      { code: "enterprise-monthly", amount_usd: "499", amount_cny: "4999", trial_days: 0,
        limits: { "user" => -1, "member" => -1, "payment" => -1, "email" => -1, "sms" => -1,
                  "ai_conversation" => -1, "domain" => -1, "website_page" => -1, "page" => -1, "entity" => -1 } }
    ].freeze

    # Highlighted as "Most popular" on the home-site pricing and in-app plan cards.
    RECOMMENDED_CODE = "starter-monthly"

    def self.limits_for(offering) = offering.fetch(:limits).slice(*Countable::Registry.keys)

    # Pure bootstrap capacity, not a paid enrollment or catalog seed. An
    # explicitly configured default (including finite zero) always takes priority.
    def self.starter_limits
      limits_for(CATALOG.find { |offering| offering[:code] == "starter-monthly" }).freeze
    end

    def self.seed!
      ApplicationRecord.transaction do
        Countable::CatalogSync.call
        CountableItem.where(key: Countable::Registry.keys).update_all(enabled: true)
        CATALOG.each_with_index do |attributes, position|
          # Explicit catalog edits/archives are authoritative; seeding never
          # rewrites a referenced offering or silently reopens an archive.
          next if Plan.exists?(code: attributes[:code])
          params = attributes.except(:limits).merge(interval: "monthly", active: true,
            is_default: position.zero? && !Plan.exists?(is_default: true), position: position + 1,
            name: I18n.t("comp_billing.standard_plans.#{attributes[:code]}.name"),
            description: I18n.t("comp_billing.standard_plans.#{attributes[:code]}.description"))
          result = Catalog::SavePlan.call(plan: Plan.new, params: params, limits: limits_for(attributes))
          raise ActiveRecord::RecordInvalid.new(result.record) unless result.status == :saved
        end
      end
    end
  end
end
