# frozen_string_literal: true

module Billing
  # Read-only order summary for the subscription checkout. Before enrollment it
  # previews the plan price, coupon and tax; afterwards it reads the issued
  # initial invoice, which stays the source of truth for what is charged.
  CheckoutQuote = Data.define(:plan_name, :interval, :currency, :trial_days, :subtotal_cents, :discount_cents,
                              :tax_cents, :total_cents, :renewal_cents, :renews_at) do
    def self.preview(plan:, currency:, customer:, coupon: nil, at: Time.current)
      subtotal = plan.price_cents_for(currency)
      discount = coupon&.applies_to_currency?(currency) ? coupon.discount_for(subtotal) : 0
      trial_days = customer.trial_used_at.nil? ? plan.trial_days.to_i : 0
      renewal_discount = recurring?(coupon&.attributes) ? discount : 0
      renews_at = trial_days.positive? ? at + trial_days.days : PlanChangePolicy.period_end(at, interval: plan.interval)
      due = taxed(subtotal - discount)
      new(plan_name: plan.name, interval: plan.interval, currency: currency, trial_days: trial_days,
          subtotal_cents: subtotal, discount_cents: discount, tax_cents: due - (subtotal - discount),
          total_cents: trial_days.positive? ? 0 : due, renewal_cents: taxed(subtotal - renewal_discount),
          renews_at: renews_at)
    end

    def self.for_invoice(invoice)
      terms = invoice.terms_snapshot
      redemption = invoice.subscription.coupon_redemption
      renewal_discount = recurring?(redemption&.terms_snapshot) ? invoice.discount_cents : 0
      new(plan_name: terms.fetch("name"), interval: terms.fetch("interval"), currency: invoice.currency, trial_days: 0,
          subtotal_cents: invoice.subtotal_cents, discount_cents: invoice.discount_cents, tax_cents: invoice.tax_cents,
          total_cents: invoice.total_cents,
          renewal_cents: taxed(invoice.subtotal_cents - renewal_discount, Integer(terms.fetch("tax_rate_bps"))),
          renews_at: invoice.period_end)
    end

    def self.taxed(cents, rate_bps = PlanChangePolicy.settings.tax_rate_bps)
      cents = [cents, 0].max
      cents + cents * rate_bps / 10_000
    end

    # A coupon keeps discounting renewals unless it applies to one cycle only.
    def self.recurring?(terms)
      return false unless terms

      terms["duration"] == "forever" || (terms["duration"] == "repeating" && terms["duration_in_cycles"].to_i > 1)
    end
    private_class_method :taxed, :recurring?

    def trial? = trial_days.positive?
  end
end
