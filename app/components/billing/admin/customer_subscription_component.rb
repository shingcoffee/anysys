# frozen_string_literal: true

module Billing
  module Admin
    # Customer presentation shares the existing eligibility and route contracts.
    class CustomerSubscriptionComponent < PlanComparisonComponent
      METER_BAR_CLASSES = { over: "bg-danger", full: "bg-warning", normal: "bg-accent" }.freeze
      USAGE_PERIODS = %w[total monthly].freeze
      HERO_TONES = {
        locked: { card: "border-warning/40 bg-linear-to-r from-warning-subtle to-surface", tile: "bg-surface text-warning shadow-xs", icon: :lock },
        trial: { card: "", tile: "bg-info-subtle text-info", icon: :clock },
        live: { card: "", tile: "bg-accent-subtle text-accent", icon: :sparkles },
        none: { card: "", tile: "bg-surface-active text-text-secondary", icon: :credit_card }
      }.freeze
      PLAN_GRID_CLASSES = { 1 => "md:max-w-sm", 2 => "md:grid-cols-2", 3 => "md:grid-cols-3" }.freeze

      # ---- hero ----

      # Free access has ended and nothing live replaces it: the admin is held
      # on this page (Billing::EnforcesPaidAccess) until a paid plan starts.
      def access_locked?
        !subscription_live? && fact(entitlements, :reason).to_s == "free_trial_ended"
      end

      def free_trial_subscription?
        subscription_live? && current_subscription.status == "trialing" && current_subscription.amount_cents.to_i.zero?
      end

      def hero_state
        return :locked if access_locked?
        return :trial if free_trial_subscription?

        has_subscription? ? :live : :none
      end

      def hero_tone = HERO_TONES.fetch(hero_state)

      def trial_headline
        days = ((current_subscription.trial_end - Time.current) / 1.day).ceil
        return I18n.t("settings_billing.subscription.hero.trial_ends_today") unless days.positive?

        I18n.t("settings_billing.subscription.hero.trial_days_left", count: days)
      end

      def trial_progress_percent
        start = current_subscription.current_period_start || current_subscription.started_at
        total = current_subscription.trial_end - start
        return 100 unless total.positive?

        ((Time.current - start) * 100 / total).round.clamp(0, 100)
      end

      # ---- plan cards ----

      def plan_grid_class = PLAN_GRID_CLASSES.fetch(plans.size, "md:grid-cols-2 xl:grid-cols-4")

      def recommended?(plan)
        plan.code == Billing::StandardPlans::RECOMMENDED_CODE && !current_plan?(plan) && !plan.free_trial?
      end

      def plan_card_class(plan)
        if current_plan?(plan) then "border-border-strong bg-canvas-elevated"
        elsif recommended?(plan) then "border-accent bg-surface shadow-md ring-1 ring-accent"
        else "border-border-subtle bg-surface shadow-xs"
        end
      end

      def headline_price(plan)
        return I18n.t("comp_billing.plan_comparison.free") if catalog_free?(plan)
        return I18n.t("common.labels.em_dash") unless catalog_currency?

        Billing::CurrencyResolver.format(plan.price_cents_for(currency), currency).delete_suffix(".00")
      end

      def price_caption(plan)
        return I18n.t("comp_billing.plan_catalog.trial", days: plan.trial_days) if plan.free_trial?

        catalog_free?(plan) ? interval_label(plan) : "#{currency} #{interval_label(plan)}"
      end

      def feature_value(plan, item)
        limit = plan.limit_for(item.key).to_i
        return I18n.t("comp_billing.plan_comparison.unlimited") if limit == Billing::PlanLimit::UNLIMITED

        amount = number_with_delimiter(limit)
        meter_period(item) == "monthly" ? "#{amount} #{I18n.t('comp_billing.plan_catalog.interval_month')}" : amount
      end

      def subscription_price
        billing_amount(current_subscription.amount_cents, current_subscription.currency)
      end

      def monthly_equivalent(plan)
        return I18n.t("common.labels.em_dash") unless catalog_currency?

        cents = plan.price_cents_for(currency)
        cents = Rational(cents, 12).round if plan.interval == "yearly"
        billing_amount(cents, currency)
      end

      def subscription_date
        date = if current_subscription.status.in?(%w[cancelled expired])
                 current_subscription.ended_at
               elsif current_subscription.cancel_at_period_end?
                 current_subscription.current_period_end
               elsif current_subscription.status == "trialing"
                 current_subscription.trial_end
               else
                 current_subscription.current_period_end
               end
        billing_date(date)
      end

      def subscription_date_key
        return "settings_billing.subscription.ended_at" if current_subscription.status.in?(%w[cancelled expired])
        return "settings_billing.subscription.cancellation_date" if current_subscription.cancel_at_period_end?

        case current_subscription.status
        when "trialing" then "settings_billing.subscription.trial_end"
        when "active" then "settings_billing.subscription.renewal_date"
        when "cancelled", "expired" then "settings_billing.subscription.ended_at"
        else "settings_billing.subscription.period_end"
        end
      end

      def form_record = current_subscription || Billing::Subscription.new
      def form_scope = "billing_subscription"

      def outstanding_change?
        fact(pending_plan_change, :status).to_s.in?(%w[awaiting_payment scheduled])
      end

      def coupon_code_value
        coupon_code.nil? ? form_value(:coupon_code) : coupon_code
      end

      def field_errors(field)
        (super + Array(fact(submitted_errors, field))).uniq
      end

      def plan_price(plan)
        catalog_currency? && plan.price_cents_for(currency).zero? ? I18n.t("comp_billing.plan_comparison.free") : formatted_price(plan)
      end

      def plan_trial(plan)
        return I18n.t("common.labels.em_dash") unless !subscription_live? && plan.trial_days.to_i.positive?

        I18n.t("comp_billing.plan_comparison.trial_days_free", days: plan.trial_days)
      end

      def trial_offer?(plan) = !subscription_live? && plan.trial_days.to_i.positive? && !plan.free_trial?

      # Customers without a paid subscription buy a plan through checkout
      # (PurchasesController); paid subscribers change plans from the card instead.
      # Onboarding starts the free trial; it can never be bought again.
      def purchasable?(plan)
        (!subscription_live? || free_trial_subscription?) && catalog_currency? &&
          !plan.free_trial? && !current_plan?(plan)
      end

      def entitlement_source_key
        return "settings_billing.subscription.entitlement_sources.free_trial_ended" if fact(entitlements, :reason).to_s == "free_trial_ended"

        "settings_billing.subscription.entitlement_sources.#{fact(entitlements, :source)}"
      end
      def yearly?(plan) = plan.interval == "yearly"

      def changes_blocked?
        catalog_currency? && subscription_live? &&
          plans.any? { |plan| !current_plan?(plan) && !plan.free_trial? && !purchasable?(plan) && !selectable?(plan) }
      end

      def coupon_card? = subscription_live? && !free_trial_subscription?
      def manage_card? = can_cancel? || can_resume?
      def coupon_summary? = coupon_benefit.present? || current_subscription&.coupon.present?

      def active_coupon_code
        fact(coupon_benefit, :code).presence || current_subscription&.coupon&.code
      end

      def interval_toggle?
        paid = plans.reject { |plan| catalog_currency? && plan.price_cents_for(currency).zero? }
        paid.map(&:interval).uniq.size > 1
      end

      def default_interval
        (subscription_live? && current_subscription&.interval).presence_in(%w[monthly yearly]) || "monthly"
      end

      def enrollment_open?(plan)
        form_value(:plan_code).to_s == plan.code && (form_errors.any? || field_errors(:coupon_code).any?)
      end

      def enrollment_error_unmatched?
        code = form_value(:plan_code).to_s
        code.blank? || plans.none? { |plan| plan.code == code }
      end

      def catalog_free?(plan)
        catalog_currency? && plan.price_cents_for(currency).zero?
      end

      def interval_button_class(interval)
        active = default_interval == interval
        base = "rounded-md px-3 py-1.5 text-body-sm font-medium transition-colors"
        active ? "#{base} bg-surface text-text-primary shadow-xs" : "#{base} text-text-secondary hover:text-text-primary"
      end

      def cancelling?
        subscription_live? && current_subscription.cancel_at_period_end?
      end

      def state_note_key
        return "comp_billing.plan_comparison.cancels_at_period_end" if cancelling?

        status = current_subscription.status
        "settings_billing.subscription.states.#{status}" if status.in?(%w[pending past_due paused cancelled expired])
      end

      def default_method_provider
        key = default_payment_method.provider
        I18n.t("settings_billing.payment_methods.providers.#{key}", default: key.to_s)
      end

      def show_one_time_payment? = one_time_payment.present?
      def one_time_dialog_open? = !!one_time_open

      def subscription_one_time_payment_path
        helpers.admin_settings_billing_subscription_one_time_payment_path(customer_id)
      end

      # One meter per enforced quota. Width is a bounded percentage so an
      # over-limit fallback (e.g. 12 / 10 on the free plan) still renders.
      def usage_meters
        limits = fact(entitlements, :limits)
        enabled_items.select { |item| item.key.in?(Billing::Countable::Registry.keys) }.map do |item|
          limit = fact(limits, item.key).to_i
          used = fact(usage, item.key)
          unlimited = limit == Billing::PlanLimit::UNLIMITED
          value = if access_locked?
                    used.nil? ? I18n.t("common.labels.em_dash") : number_with_delimiter(used)
                  else
                    I18n.t("settings_billing.subscription.usage_value",
                           used: used.is_a?(Numeric) ? number_with_delimiter(used) : I18n.t("common.labels.em_dash"),
                           limit: unlimited ? I18n.t("comp_billing.plan_comparison.unlimited") : number_with_delimiter(limit))
                  end
          { label: item.label, value: value, period: meter_period(item) }.merge(meter(used, limit, unlimited))
        end
      end

      def usage_meter_groups
        grouped = usage_meters.group_by { |meter| meter[:period].to_s }
        USAGE_PERIODS.filter_map do |period|
          meters = grouped[period]
          next if meters.blank?

          { period: period, label: I18n.t("comp_billing.countable_items_form.period.#{period}"), meters: meters }
        end
      end

      def usage_description
        expires_at = fact(entitlements, :expires_at)
        [I18n.t(entitlement_source_key),
         (I18n.t("settings_billing.subscription.access_until", date: billing_date(expires_at)) if expires_at)].compact.join(" ")
      end

      # Usage is folded by default, so its header flags the worst quota state.
      def usage_alert_state
        return @usage_alert_state if defined?(@usage_alert_state)

        states = usage_meters.map { |meter| meter[:state] }
        @usage_alert_state = %i[over full].find { |state| states.include?(state) }
      end

      def meter_value_class(meter)
        return "text-danger" if meter[:state] == :over
        return "text-text-muted" if meter[:percent].nil?

        "text-text-primary"
      end

      private

      def meter_period(item)
        raw = item.respond_to?(:period) ? item.period : fact(item, :period)
        raw.presence&.to_s.presence || "total"
      end

      def meter(used, limit, unlimited)
        return { percent: nil, state: :normal } if unlimited || !used.is_a?(Numeric) || limit <= 0

        { percent: [(used * 100.0 / limit).round, 100].min, state: meter_state(used, limit) }
      end

      def meter_state(used, limit)
        return :over if used > limit
        return :full if used == limit

        :normal
      end
    end
  end
end
