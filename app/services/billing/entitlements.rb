# frozen_string_literal: true

module Billing
  module Entitlements
    State = Struct.new(:source, :plan_snapshot, :expires_at, :limits, :reason, keyword_init: true) do
      # The free fallback, or a subscription to a plan that costs nothing.
      def free? = source == :free || (source != :platform && plan_snapshot["amount_cents"] == 0)
    end
    module_function

    def for(customer:, at: Time.current)
      if customer.id == Quota::PLATFORM_OWNER_CUSTOMER_ID
        return state(:platform, {}, nil, Countable::Registry.keys.to_h { |key| [key, PlanLimit::UNLIMITED] })
      end
      subscription = current_subscription(customer: customer, at: at)
      if subscription && %w[active trialing past_due].include?(subscription.status)
        boundary = PlanChangePolicy.period_boundary(subscription)
        if boundary && at < boundary && %w[active trialing].include?(subscription.status)
          return purchased(subscription, subscription.status == "trialing" ? :trial : :purchased, boundary)
        end
        deadline = PlanChangePolicy.access_deadline(subscription) if boundary
        if deadline && at < deadline && !subscription.cancel_at_period_end?
          return purchased(subscription, :grace, deadline)
        end
      end
      fallback(customer: customer, at: at)
    end

    def current_subscription(customer:, at: Time.current)
      subscription = Subscription.unscoped_by_tenant.where(customer_id: customer.id).live.order(:id).first
      return unless subscription
      subscription unless PlanChangePolicy.expiration_at(subscription: subscription, at: at)
    end

    # Without a customer this only checks the configured free plan. With one, a
    # time-limited free plan (Plan#free_trial?) lasts trial_days from signup.
    def fallback(customer: nil, at: Time.current)
      plan = Plan.default_plan
      unless plan
        # Absence is ordinary before the platform configures billing. Do not
        # create rows on a quota read or freeze signup/core resource creation.
        unless Plan.exists?(is_default: true)
          limits = StandardPlans.starter_limits
          return state(:free, { "code" => "starter-monthly", "name" => I18n.t("comp_billing.standard_plans.starter-monthly.name"),
            "amount_cents" => 0, "interval" => "monthly", "limits" => limits }, nil, limits)
        end
      end
      limits = Countable::Registry.keys.to_h { |key| [key, plan ? plan.limit_for(key) : 0] }
      valid = plan && plan.free? && limits.values.all? { |value| value >= 0 }
      unless valid
        return state(:free, {}, nil, Countable::Registry.keys.to_h { |key| [key, 0] }, :fallback_configuration_invalid)
      end
      snapshot = { "plan_id" => plan.id, "code" => plan.code, "name" => plan.name, "limits" => limits }
      return state(:free, snapshot, nil, limits) unless customer && plan.free_trial?

      ends_at = customer.created_at + plan.trial_days.days
      return state(:free, snapshot, ends_at, limits) if at < ends_at

      state(:free, snapshot, nil, Countable::Registry.keys.to_h { |key| [key, 0] }, :free_trial_ended)
    end

    def purchased(subscription, source, deadline)
      snapshot = subscription.plan_snapshot
      limits = Countable::Registry.keys.to_h { |key| [key, snapshot.fetch("limits", {}).fetch(key, 0)] }
      state(source, snapshot, deadline, limits)
    end

    def state(source, snapshot, deadline, limits, reason = nil)
      State.new(source: source, plan_snapshot: Result.freeze_value(snapshot.deep_dup),
        expires_at: deadline, limits: Result.freeze_value(limits), reason: reason).freeze
    end
  end
end
