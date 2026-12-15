# frozen_string_literal: true

module Billing
  # Read-only facts for the admin-shell purchase/pay banner. Never cached.
  module PurchasePrompt
    Prompt = Data.define(:kind, :reason, :plan_name, :invoice_count, :invoice_id, :invoice_number,
                         :outstanding, :due_at, :overdue, :access_deadline)
    UNPAID_STATUSES = %w[open uncollectible].freeze
    # Entitlements reads these live rows as free, but the customer already holds
    # a subscription that the billing page resumes or completes.
    HELD_STATUSES = %w[pending paused].freeze
    module_function

    def for(customer:, at: Time.current)
      return if customer.nil? || customer.id == Quota::PLATFORM_OWNER_CUSTOMER_ID

      unpaid = Invoice.unscoped_by_tenant.where(customer_id: customer.id, status: UNPAID_STATUSES)
      oldest = unpaid.order(Arel.sql("due_at ASC NULLS LAST"), :id).first
      return unpaid_prompt(customer, oldest, unpaid, at) if oldest

      entitlements = Entitlements.for(customer: customer, at: at)
      return unless entitlements.free?
      return if Subscription.unscoped_by_tenant.where(customer_id: customer.id, status: HELD_STATUSES).exists?
      return unless Plan.active.where("amount_usd > 0 OR amount_cny > 0").exists?

      Prompt.new(kind: :free_plan, reason: nil, plan_name: entitlements.plan_snapshot["name"].presence,
        invoice_count: 0, invoice_id: nil, invoice_number: nil, outstanding: [].freeze,
        due_at: nil, overdue: false, access_deadline: nil)
    end

    def unpaid_prompt(customer, oldest, unpaid, at)
      rows = unpaid.group(:currency).order(:currency).pluck(:currency, Arel.sql("SUM(total_cents)"), Arel.sql("COUNT(*)"))
      invoice_count = rows.sum { |(_, _, count)| count.to_i }
      subscription = oldest.subscription
      entitlements = Entitlements.for(customer: customer, at: at)
      access_deadline = entitlements.source == :grace ? entitlements.expires_at : nil
      reason = if access_deadline
        :keep_access
      elsif oldest.purpose == "initial" && subscription&.status == "pending"
        :activate
      else
        :settle
      end
      Prompt.new(
        kind: :unpaid_invoice, reason: reason,
        plan_name: (subscription&.plan_snapshot || {})["name"].presence || subscription&.plan&.name,
        invoice_count: invoice_count,
        invoice_id: invoice_count == 1 ? oldest.id : nil,
        invoice_number: invoice_count == 1 ? oldest.number : nil,
        outstanding: rows.map { |currency, cents, _| { currency: currency, total_cents: cents.to_i }.freeze }.freeze,
        due_at: oldest.due_at, overdue: oldest.due_at.present? && oldest.due_at <= at,
        access_deadline: access_deadline)
    end
    private_class_method :unpaid_prompt
  end
end
