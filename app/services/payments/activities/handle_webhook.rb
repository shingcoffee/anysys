# frozen_string_literal: true

module Payments
  module Activities
    # Applies a verified PSP notification. The gateway turns its own payload into
    # normalized events (Gateways::Base#parse_webhook); this class binds each
    # event to records owned by the merchant whose key signed it, then applies it.
    class HandleWebhook
      def self.call(...) = new(...).call

      def initialize(provider:, verified_payload:, signing_merchant_id: nil, signing_account_id: nil)
        @provider = provider.to_s
        @payload = verified_payload
        @signing_merchant_id = signing_merchant_id
        @signing_account_id = signing_account_id
      end

      def call
        # Raises for an unregistered provider rather than acknowledging a
        # verified event nothing acted on.
        gateway_class = Payments::Gateways.for(provider)
        @account = verified_account
        return unless account

        # Authorization events belong to Billing even when there is no trade
        # reference, or an agreement callback also carries trade-shaped fields.
        authorization = Billing::PaymentAuthorization.handle_verified_event!(account: account, payload: @payload)
        return project_authorization!(authorization) if authorization

        gateway_class.new(account: account).parse_webhook(@payload).each do |event|
          case event[:kind]
          when :payment    then apply_payment(event)
          when :refund     then apply_refund(event)
          when :dispute    then apply_dispute(event)
          when :card_setup then apply_card_setup(event)
          end
        end
      end

      private

      attr_reader :provider, :account

      # A replayed success only retries the invoice projection. A verified
      # capture still outranks a locally failed/closed payment, but nothing
      # overwrites a success.
      def apply_payment(event)
        payment = find_payment(out_trade_no: event[:out_trade_no]) if event[:out_trade_no].present?
        return unless payment

        Current.customer = payment.payment_order.customer
        if payment.status == "succeeded"
          RecordCapture.settle_invoice!(payment)
        elsif event[:state] == :succeeded
          captured = RecordCapture.call(
            payment: payment, amount: notified_amount(event, payment), currency: event[:currency],
            psp_transaction_id: event[:psp_transaction_id], at: event[:settled_at], notify: event[:notify]
          )
          return unless captured
        elsif event[:state] == :closed
          payment.mark_closed!
        end
        apply_card_setup(event[:card_setup]) if event[:card_setup]
      end

      # mark_succeeded!/mark_failed! are terminal-idempotent; mark_succeeded!
      # recalculates the order to partial_refund/refunded.
      def apply_refund(event)
        scope = Payments::Refund.unscoped_by_tenant.joins(:payment)
                                .where(payments: { provider: provider, customer_id: account.customer_id })
        owned = ->(refund) { signed_by_owner?(refund.payment) }
        refund = scope.where(out_refund_no: event[:out_refund_no]).detect(&owned) if event[:out_refund_no].present?
        refund ||= scope.where(psp_refund_id: event[:psp_refund_id]).detect(&owned) if event[:psp_refund_id].present?
        return unless refund
        return if event[:psp_refund_id].present? && refund.psp_refund_id.present? && refund.psp_refund_id != event[:psp_refund_id]
        return reject_refund_mismatch(refund, event[:assertion]) unless refund_assertion_matches?(refund, **event[:assertion])

        Current.customer = refund.payment.payment_order.customer
        if event[:success]
          refund.mark_succeeded!(at: event[:settled_at], psp_refund_id: event[:psp_refund_id] || refund.psp_refund_id,
                                 notify: event[:notify])
        else
          refund.mark_failed!(notify: event[:notify])
        end
      end

      # Upserted by (provider, psp_dispute_id) so created → updated → closed
      # converge on one row. Events are deduped but not ordered: a delayed
      # non-terminal event must not reopen a resolved dispute.
      def apply_dispute(event)
        return unless event[:psp_dispute_id].present? && event[:psp_transaction_id].present?

        payment = find_payment(psp_transaction_id: event[:psp_transaction_id])
        return unless payment

        Current.customer = payment.payment_order.customer
        amount = event.key?(:amount_minor) ? minor_to_major(event[:amount_minor], payment.payment_order.currency) : event[:amount]
        dispute = Payments::Dispute.unscoped_by_tenant.find_or_initialize_by(provider: provider, psp_dispute_id: event[:psp_dispute_id])
        dispute.payment = payment
        dispute.customer_id ||= payment.customer_id
        dispute.reason = event[:reason] if event[:reason].present?
        if amount.to_d.positive?
          dispute.amount = amount
        elsif dispute.new_record?
          dispute.amount = 0
        end
        dispute.raw = event[:raw]
        dispute.opened_at ||= Time.zone.now

        resolved = Payments::Dispute::RESOLVED_STATUSES
        dispute.status = event[:status] unless dispute.persisted? && resolved.include?(dispute.status) && !resolved.include?(event[:status])
        dispute.resolved_at = Time.zone.now if resolved.include?(dispute.status) && dispute.resolved_at.nil?
        dispute.save!
      end

      # Backfills card details on the pending PaymentMethod placeholder created by
      # VaultCard or checkout save-card (pending:<setup_intent_id|payment_intent_id>).
      # The setup object does not embed card details, so they are fetched from the
      # PSP. The signing merchant must belong to the placeholder's customer, or any
      # merchant could overwrite another tenant's pending row.
      def apply_card_setup(event)
        psp_customer_id = event[:psp_customer_id]
        psp_payment_method_id = event[:psp_payment_method_id]
        return unless psp_customer_id.present? && psp_payment_method_id.present? && event[:setup_intent_id].present?

        payment_method = Payments::PaymentMethod.unscoped_by_tenant.find_by(
          provider: provider, customer_id: account.customer_id, psp_customer_id: psp_customer_id,
          psp_payment_method_id: "#{Payments::PaymentMethod::PENDING_TOKEN_PREFIX}#{event[:setup_intent_id]}"
        )
        return unless payment_method && account.customer_id == payment_method.customer_id

        Current.customer = payment_method.customer
        card = Payments::Gateway.fetch_payment_method(customer: payment_method.customer, provider: provider,
                                                      psp_pm_id: psp_payment_method_id, merchant_account: account,
                                                      historical: true)
        placeholder = payment_method.psp_payment_method_id
        payment_method.with_lock do
          return unless payment_method.psp_payment_method_id == placeholder && payment_method.psp_customer_id == psp_customer_id

          payment_method.update!(psp_payment_method_id: psp_payment_method_id, brand: card[:brand], last4: card[:last4],
                                 exp_month: card[:exp_month], exp_year: card[:exp_year])
        end
        authorization = Billing::PaymentAuthorization.sync_payment_method!(
          payment_method: payment_method,
          verified_event: Billing::PaymentAuthorization.verified_event(account: account, payload: event[:raw])
        )
        project_authorization!(authorization) if authorization
      end

      def project_authorization!(result)
        Current.customer = result.payment_method.customer if result.payment_method
        if result.status == :pending && result.reason.in?(%i[authorization_unknown authorization_unavailable])
          raise Payments::Errors::TransportError, "billing authorization projection unavailable: #{result.reason}"
        end
        result
      end

      # Identity comes from signature verification, never from the record named
      # by the payload. Disabled accounts still own their historical operations.
      def verified_account
        scope = Payments::MerchantAccount.unscoped_by_tenant.where(provider: provider)
        if @signing_account_id.present?
          # The dispatcher already verified this exact row. Merchant routing
          # labels can change after receipt; rechecking today's label would drop
          # a genuine historical settlement.
          scope.find_by(id: @signing_account_id) ||
            raise(Payments::Errors::CredentialsMissing, "verified webhook account identity is unavailable")
        elsif @signing_merchant_id.present?
          scope.find_by(merchant_id: @signing_merchant_id)
        end
      end

      def find_payment(**identifiers)
        Payments::Payment.unscoped_by_tenant
                         .where(provider: provider, customer_id: account.customer_id, **identifiers)
                         .detect { |payment| signed_by_owner?(payment) }
      end

      # The signature proves "some known merchant signed", not "the merchant for
      # this trade signed". Without this, merchant A's credentials could flip
      # merchant B's payment by naming B's trade number.
      def signed_by_owner?(payment)
        return false unless payment.provider == provider && account.provider == provider
        return false unless account.customer_id == payment.customer_id

        if payment.merchant_account_id.present?
          payment.merchant_account_id == account.id
        else
          # Pre-snapshot operations used the environment's single account row.
          account.mode == CredentialResolver.default_mode
        end
      end

      def notified_amount(event, payment)
        return event[:amount] unless event.key?(:amount_minor)

        minor_to_major(event[:amount_minor], event[:currency].presence || payment.payment_order.currency)
      end

      def minor_to_major(value, currency) = Payments::Money.from_smallest_unit(value, currency)&.amount

      # A verified callback still has to describe THIS refund: same parent payment
      # (trade or PSP capture id), amount and currency. A mismatch stays
      # non-terminal for review; the verified payload remains in the webhook ledger.
      def refund_assertion_matches?(refund, amount:, currency:, out_trade_no: nil, psp_transaction_id: nil)
        payment = refund.payment
        return false if out_trade_no.blank? && psp_transaction_id.blank?
        return false if out_trade_no.present? && out_trade_no != payment.out_trade_no
        return false if psp_transaction_id.present? && psp_transaction_id != payment.psp_transaction_id

        currency.is_a?(String) && currency.upcase == payment.payment_order.currency.to_s.upcase && amount == refund.amount
      end

      def reject_refund_mismatch(refund, assertion)
        Rails.logger.error(
          "[payments.webhook] refund mismatch out_refund_no=#{refund.out_refund_no} " \
          "expected=#{refund.amount} #{refund.payment.payment_order.currency} " \
          "trade=#{refund.payment.out_trade_no} psp_transaction_id=#{refund.payment.psp_transaction_id} " \
          "notified=#{assertion.inspect}; not settling"
        )
        nil
      end
    end
  end
end
