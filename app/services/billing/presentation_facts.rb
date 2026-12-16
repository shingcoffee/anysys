# frozen_string_literal: true

module Billing
  # Read-only projections for already-authorized billing records. Commands still
  # revalidate under their own locks; these facts never authorize a charge or
  # reserve a coupon cycle, and never include provider tokens or credentials.
  module PresentationFacts
    REASON_KEYS = {
      no_active_subscription: "admin_settings.flash.billing.no_active_subscription",
      coupon_not_found: "admin_settings.flash.coupon_redemptions.not_found",
      already_applied: "admin_settings.flash.coupon_redemptions.already_applied",
      not_redeemable: "admin_settings.flash.coupon_redemptions.not_redeemable"
    }.freeze
    PURPOSE_RANK = { "initial" => 0, "renewal" => 1, "proration" => 2 }.freeze

    CollectionFacts = Data.define(:policy, :tenant_matches, :currency_matches, :unresolved, :captured, :attempt,
                                  :off_session_unresolved, :recoverable, :ended, :within_deadline, :readiness)
    private_constant :REASON_KEYS, :PURPOSE_RANK, :CollectionFacts

    class << self
      def reason_key(reason)
        return unless reason
        key = REASON_KEYS.fetch(reason.to_sym) { "admin_settings.flash.billing.reasons.#{reason}" }
        I18n.exists?(key) ? key : "admin_settings.flash.billing.command_invalid"
      end

      def usage(customer:)
        quota = ::Billing::Quota.for(customer)
        ::Billing::Countable::Registry.keys.to_h { |key| [key, quota.usage(key)] }
      end

      def coupon_benefit(subscription:, pending_change: nil)
        return unless subscription
        redemption = ::Billing::CouponRedemption.where(customer_id: subscription.customer_id,
                                                        billing_subscription_id: subscription.id).first
        return unless redemption

        terms = redemption.terms_snapshot
        maximum = case terms.fetch("duration")
        when "once" then 1
        when "repeating" then terms.fetch("duration_in_cycles")
        when "forever" then nil
        else raise ArgumentError, "Invalid accepted coupon duration"
        end
        remaining = maximum && [maximum - redemption.cycles_used, 0].max
        next_terms = pending_change&.status == "scheduled" ? pending_change.target_snapshot : subscription.plan_snapshot
        reason = if !::Billing::Subscription::LIVE_STATUSES.include?(subscription.status)
          :subscription_ended
        elsif terms.fetch("discount_type") == "fixed" && terms.fetch("currency") != subscription.currency
          :currency_mismatch
        elsif remaining == 0
          :exhausted
        elsif next_terms.fetch("amount_cents").zero?
          :free_cycle
        end
        key = case reason
        when nil then "comp_billing.subscription_coupon.eligible_next"
        when :exhausted then "comp_billing.subscription_coupon.exhausted"
        when :currency_mismatch then "comp_billing.subscription_coupon.currency_mismatch"
        when :free_cycle then "comp_billing.subscription_coupon.invoice_count_hint"
        else reason_key(reason)
        end
        terms.symbolize_keys.merge(redemption_id: redemption.id, cycles_used: redemption.cycles_used,
                                   remaining_cycles: remaining, eligible: reason.nil?, reason: reason, reason_key: key)
      end

      def subscription_actions(subscription:, pending_change:, at: Time.current)
        boundary = subscription && ::Billing::PlanChangePolicy.period_boundary(subscription)
        can_resume = subscription && %w[active trialing past_due].include?(subscription.status) &&
                     subscription.cancel_at_period_end? && boundary && at < boundary
        can_cancel = subscription && ::Billing::Subscription::LIVE_STATUSES.include?(subscription.status) &&
                     !subscription.cancel_at_period_end? && change_cancellable?(pending_change)
        { can_resume: !!can_resume, can_cancel: !!can_cancel }
      end

      def subscription_recovery(subscription:, invoices:, entitlements:, actions:)
        needs_recovery = invoices.any? || subscription&.status.in?(%w[pending past_due paused cancelled expired]) ||
                         entitlements.source == :grace
        return unless needs_recovery

        grace = if subscription && ::Billing::PlanChangePolicy.period_boundary(subscription) &&
                   (subscription.status.in?(%w[pending past_due]) || entitlements.source == :grace)
          ::Billing::PlanChangePolicy.access_deadline(subscription)
        end
        state_key = "settings_billing.subscription.states.#{subscription&.status}"
        actions.merge(invoices: invoices, grace_deadline: grace,
                      reason_key: I18n.exists?(state_key) ? state_key : "settings_billing.subscription.recovery_hint")
      end

      def provider_options(customer:, currency:)
        ::Billing::AvailableProviders.call(customer: customer, currency: currency).map do |option|
          compatible = option.fetch(:supported_currencies).include?(currency)
          option.merge(enabled: compatible, currency_compatible: compatible,
                       reason_key: compatible ? nil : "settings_billing.payment_methods.currency_incompatible")
        end
      end

      def can_cancel_immediately?(subscription:)
        ::Billing::Subscription::LIVE_STATUSES.include?(subscription.status)
      end

      def method_readiness(payment_method:, currency:, provider_options:)
        method = payment_method
        descriptor = provider_options.find { |option| option.fetch(:key).to_s == method.provider }
        mandate = method.payments_subscription
        enabled = descriptor && descriptor.fetch(:enabled)
        compatible = mandate && mandate.currency.to_s.upcase == currency && method_currencies(method, descriptor).include?(currency)
        removed = method.removed? || method.removed_at.present?
        reason = method_reason(method, mandate, descriptor, currency, removed: removed, enabled: enabled, compatible: compatible)
        charge_ready = method.active? && !removed && !!enabled && !!compatible && reason.nil?
        key = if charge_ready
          "settings_billing.payment_methods.readiness.active"
        elsif removed || !method.active?
          "settings_billing.payment_methods.readiness.#{removed ? 'removed' : method.status}"
        else
          reason_key(reason)
        end
        { active: method.active? && !removed, removed: removed, enabled: !!enabled,
          currency_compatible: !!compatible, charge_ready: charge_ready, ready: charge_ready,
          default_eligible: charge_ready, reason: reason, reason_key: key }
      end

      def one_time_provider_options(currency:)
        ::Billing::OneTimeProviders.call(currency: currency)
      end

      def invoice_collection(invoice:, owner_actions: false, at: Time.current)
        facts = collection_facts(invoice, at)
        policy = facts.policy
        reason = collection_reason(invoice, facts)
        state = collection_state(invoice, facts)
        safe = facts.tenant_matches && !facts.unresolved
        collectible = facts.currency_matches && facts.recoverable && policy[:valid] && facts.within_deadline && !facts.ended
        can_retry = safe && collectible && (invoice.total_cents.zero? || (policy[:mode] == "gateway" && facts.readiness.nil?))
        can_pay_one_time = facts.tenant_matches && !facts.captured && !facts.off_session_unresolved && collectible &&
                           invoice.total_cents.positive?
        next_attempt = invoice.next_attempt_at if state == "retry_wait" && invoice.next_attempt_at &&
                                                   policy[:deadline] && invoice.next_attempt_at <= policy[:deadline]
        { state: state, recorded_state: invoice.collection_state, recorded_mode: invoice.collection_mode,
          effective_mode: policy[:mode], policy_valid: policy[:valid], deadline: policy[:deadline], next_attempt_at: next_attempt,
          failed_attempts: invoice.attempt_count, unresolved: facts.unresolved, reason: reason,
          reason_key: reason == :invoice_policy_invalid ? "comp_billing.collection.states.unavailable" : reason_key(reason),
          can_retry: !!can_retry, can_mark_paid: !!(owner_actions && safe && facts.recoverable),
          can_void: !!(owner_actions && safe && %w[draft open uncollectible].include?(invoice.status)),
          can_authorize_collection: !!(owner_actions && safe && facts.recoverable && policy[:valid] && facts.currency_matches),
          can_pay_one_time: !!can_pay_one_time }
      end

      def subscription_one_time_payment(subscription:, invoices:, at: Time.current)
        payable = Array(invoices).sort_by { |invoice| [PURPOSE_RANK.fetch(invoice.purpose, 3), invoice.due_at || Time.at(0), invoice.id] }
                                 .find { |invoice| invoice_collection(invoice: invoice, at: at)[:can_pay_one_time] }
        return unpaid_invoice_projection(payable) if payable
        return unless subscription && ::Billing::Subscription::LIVE_STATUSES.include?(subscription.status) &&
                      !::Billing::PlanChangePolicy.expiration_at(subscription: subscription, at: at)

        draft_projection(subscription) || renewal_projection(subscription, at)
      end

      # +invoices+ must already be scoped to one tenant. Balances stay per
      # currency; they are never converted or summed across currencies.
      def invoice_summary(invoices:)
        unpaid = invoices.where(status: %w[open uncollectible])
        outstanding = unpaid.group(:currency).order(:currency).pluck(:currency, Arel.sql("SUM(total_cents)"), Arel.sql("COUNT(*)"))
                            .map { |currency, cents, count| { currency: currency, total_cents: cents.to_i, count: count } }
        { outstanding: outstanding, unpaid_count: outstanding.sum { |row| row[:count] },
          last_paid: invoices.where(status: "paid").where.not(paid_at: nil).order(paid_at: :desc, id: :desc).first }
      end

      private

        def change_cancellable?(change)
          return true unless change
          change.invoices.all? do |invoice|
            invoice.customer_id == change.customer_id &&
              (invoice.void? || (%w[draft open uncollectible].include?(invoice.status) && !::Billing::Collector.unresolved?(invoice)))
          end
        end

        def method_currencies(method, descriptor)
          if descriptor
            descriptor.fetch(:supported_currencies)
          elsif ::Payments::Gateways.keys.map(&:to_s).include?(method.provider)
            ::Payments::Gateways.for(method.provider).supported_currencies.map(&:upcase)
          else
            []
          end
        end

        def method_reason(method, mandate, descriptor, currency, removed:, enabled:, compatible:)
          return :method_removed if removed
          reason = ::Billing::Providers.readiness_reason(payment_method: method)
          return reason unless method.active?
          return :currency_not_supported unless %w[USD CNY].include?(currency)
          return :currency_mismatch if mandate && mandate.currency.to_s.upcase != currency

          reason || (:reauthorization_required if descriptor && !enabled && descriptor[:reason_key]) ||
            (:provider_unavailable unless enabled) || (:currency_mismatch unless compatible)
        end

        def collection_facts(invoice, at)
          subscription = invoice.subscription
          attempt = invoice.collection_attempts.inflight.order(ordinal: :desc, id: :desc).first
          policy = invoice_policy(invoice)
          recoverable = %w[open uncollectible].include?(invoice.status)
          readiness = if recoverable && policy[:valid] && invoice.total_cents.positive? && policy[:mode] == "gateway"
            method = ::Billing::PaymentMethod.where(customer_id: invoice.customer_id).default_method.first
            ::Billing::Providers.readiness_reason(payment_method: method, invoice: invoice)
          end
          CollectionFacts.new(
            policy: policy, attempt: attempt, recoverable: recoverable, readiness: readiness,
            tenant_matches: subscription.customer_id == invoice.customer_id && (!attempt || attempt.customer_id == invoice.customer_id),
            currency_matches: invoice.currency == subscription.currency,
            unresolved: ::Billing::Collector.unresolved?(invoice),
            captured: ::Billing::Collector.platform_payments(invoice).where(status: "succeeded").where.not(id: invoice.payment_id).exists?,
            off_session_unresolved: invoice.collection_attempts.inflight.off_session.exists?,
            ended: %w[cancelled expired].include?(subscription.status),
            within_deadline: !!(policy[:deadline] && at <= policy[:deadline])
          )
        end

        def collection_reason(invoice, facts)
          if !facts.tenant_matches
            :tenant_mismatch
          elsif !facts.currency_matches
            :currency_mismatch
          elsif !facts.policy[:valid] && !invoice.draft?
            :invoice_policy_invalid
          elsif facts.unresolved
            :collection_in_flight
          elsif facts.recoverable && (facts.ended || !facts.within_deadline)
            :request_expired
          else
            facts.readiness || invoice.failure_code.presence&.to_sym
          end
        end

        def collection_state(invoice, facts)
          if invoice.paid?
            "settled"
          elsif invoice.void?
            "stopped"
          elsif invoice.draft?
            "draft"
          elsif !facts.tenant_matches || !facts.currency_matches || !facts.policy[:valid]
            "unavailable"
          elsif facts.captured
            "reconciliation_required"
          elsif facts.unresolved
            facts.attempt&.state == "requires_action" ? "requires_action" : "pending"
          elsif facts.ended || !facts.within_deadline
            "stopped"
          elsif invoice.total_cents.positive? && facts.policy[:mode] == "manual"
            "manual"
          elsif facts.readiness
            "blocked"
          elsif invoice.uncollectible?
            "exhausted"
          else
            invoice.collection_state == "blocked" ? "ready" : invoice.collection_state
          end
        end

        def unpaid_invoice_projection(invoice)
          one_time_projection(:unpaid_invoice, invoice_id: invoice.id, invoice_number: invoice.number,
            amount_cents: invoice.total_cents, currency: invoice.currency, period_start: invoice.period_start,
            period_end: invoice.period_end, due_at: invoice.due_at)
        end

        def draft_projection(subscription)
          draft = subscription.invoices.where(status: "draft").order(:id).detect do |candidate|
            ::Billing::PlanChangePolicy.accepted_invoice?(invoice: candidate, subscription: subscription)
          end
          return unless draft

          subtotal = [draft.line_items.where(kind: %w[subscription proration]).sum(:amount_cents), 0].max
          total = subtotal + (subtotal * draft.terms_snapshot["tax_rate_bps"].to_i / 10_000)
          return unless total.positive? && %w[USD CNY].include?(draft.currency)

          one_time_projection(draft.purpose == "proration" ? :draft_proration : :draft_initial, invoice_id: draft.id,
            invoice_number: nil, amount_cents: total, currency: draft.currency, period_start: draft.period_start,
            period_end: draft.period_end, due_at: draft.due_at)
        end

        def renewal_projection(subscription, at)
          return unless %w[active trialing past_due].include?(subscription.status) && !subscription.cancel_at_period_end?
          boundary = ::Billing::PlanChangePolicy.period_boundary(subscription)
          return unless boundary && at >= boundary && ::Billing::PlanChangePolicy.renewal_invoice(subscription).nil?

          change = subscription.pending_plan_change
          target = change&.status == "scheduled" ? change.target_snapshot : subscription.plan_snapshot
          base_cents = target["amount_cents"].to_i
          return unless base_cents.positive? && %w[USD CNY].include?(subscription.currency)

          total = base_cents + (base_cents * ::Billing::PlanChangePolicy.settings.tax_rate_bps / 10_000)
          reset_anchor = change&.status == "scheduled" && target["interval"] != subscription.interval
          day = reset_anchor ? boundary.day : subscription.billing_anchor_day || boundary.day
          month = reset_anchor ? boundary.month : subscription.billing_anchor_month || boundary.month
          finish = ::Billing::PlanChangePolicy.period_end(boundary, interval: target.fetch("interval"),
            anchor_day: day, anchor_month: month)
          one_time_projection(:renewal, invoice_id: nil, invoice_number: nil, amount_cents: total, currency: subscription.currency,
            period_start: boundary, period_end: finish, due_at: boundary)
        end

        def one_time_projection(kind, **attributes)
          { kind: kind, **attributes, providers: one_time_provider_options(currency: attributes.fetch(:currency)) }
        end

        def invoice_policy(invoice)
          # An incomplete or contradictory issued policy is surfaced, never filled
          # from today's settings or an unrelated default method's currency.
          terms = invoice.terms_snapshot
          modes = ::Billing::Settings::COLLECTION_MODES
          valid = terms.is_a?(Hash) && modes.include?(terms["collection_mode"]) &&
                  terms["collection_mode"] == invoice.collection_mode && terms["currency"] == invoice.currency &&
                  terms["grace_period_days"].is_a?(Integer) && terms["grace_period_days"] >= 0 &&
                  %w[USD CNY].include?(invoice.currency) && invoice.due_at.present? &&
                  (invoice.collection_override_mode.blank? || modes.include?(invoice.collection_override_mode))
          deadline = invoice.collection_deadline if valid
          { valid: valid && deadline.present?, mode: valid ? invoice.effective_collection_mode : nil, deadline: deadline }
        end
    end
  end
end
