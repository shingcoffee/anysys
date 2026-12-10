# frozen_string_literal: true

module Payments
  # Who may read a payment on the public result page and status poll. Commerce
  # payments are open to whoever holds their high-entropy out_trade_no; billing
  # collection attempts use predictable references, so only the platform owner
  # and administrators of the paying tenant may read them.
  module ResultAccess
    module_function

    def allowed?(payment:, user:)
      return true unless payment.billing_collection?
      return false unless user
      return true if user.platform_owner?

      user.admin_or_owner? &&
        Billing::CollectionAttempt.unscoped_by_tenant.exists?(payment_id: payment.id, customer_id: user.customer_id)
    end
  end
end
