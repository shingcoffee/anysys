# frozen_string_literal: true

module Member
  module Payments
    # Member self-service: manage vaulted card and wallet payment methods.
    #
    # Authorization: member role is enforced by RouteAuthorization (URL gate)
    # and Member::BaseController#authorize_owned! (record gate).
    # Every record action MUST scope by BOTH customer_id (TenantScoped) AND
    # user_id (via .for_user(current_user.id)) to enforce member isolation.
    #
    # This is NOT a preview surface — admin users are NOT admitted to any action.
    class PaymentMethodsController < BaseController
      WALLET_ERROR_FLASHES = {
        ::Payments::Errors::SetupLimitReached => "comp_payments.flash.wallet_setup_limit",
        ::Payments::Errors::TenantMismatch    => "comp_payments.flash.wallet_tenant_mismatch"
      }.freeze

      before_action :set_payment_method, only: :destroy

      def index
        # Only confirmed cards (real PSP token). A vault flow still awaiting its
        # setup_intent.succeeded webhook holds a "pending:" placeholder token and
        # must not surface as a usable saved card.
        @payment_methods = scoped_methods.chargeable.order(created_at: :desc)

        render ::Payments::Member::PaymentMethodsComponent.new(
          payment_methods:  @payment_methods,
          setup_intent_url: setup_intent_member_payments_payment_methods_path(current_customer_id),
          create_url:       member_payments_payment_methods_path(current_customer_id),
          destroy_url_proc: ->(pm) { member_payments_payment_method_path(current_customer_id, pm) },
          publishable_key:  stripe_publishable_key,
          wallets:          wallet_entries
        )
      end

      # POST /wallet — start a wallet vault for params[:provider]. VaultWallet
      # reserves the pending row inside the call, so the member wallet_return
      # URL with that row's id cannot be built beforehand. The PSP is sent the
      # collection wallet_return URL (provider query only, no secrets); that
      # action resolves the member's own pending row for that provider
      # server-side. The PSP may also append query params; they are ignored
      # for lookup.
      def wallet
        gateway = eligible_wallet_gateway
        unless gateway
          return back_to_methods alert: t("comp_payments.flash.wallet_unavailable",
                                          provider: ::Payments::Gateways.display_name_for(params[:provider]))
        end

        result = ::Payments::Activities::VaultWallet.call(
          customer:   current_customer,
          user:       current_user,
          provider:   gateway.key,
          return_url: wallet_return_member_payments_payment_methods_url(current_customer_id, provider: gateway.key),
          cancel_url: member_payments_payment_methods_url(current_customer_id)
        )
        unless gateway.redirect_url_allowed?(result[:approve_url])
          result[:payment_method].mark_removed!
          return back_to_methods alert: t("comp_payments.flash.wallet_approve_invalid", provider: gateway.display_name)
        end

        redirect_to result[:approve_url], allow_other_host: true
      rescue ::Payments::Errors::Error => e
        back_to_methods alert: wallet_error_message(e, gateway.display_name)
      end

      # GET collection or member wallet_return — complete a pending wallet vault.
      def wallet_return
        complete_wallet_setup
      end

      # POST /payment_methods/:id/confirmation — re-check a pending wallet vault.
      def confirmation
        complete_wallet_setup
      end

      # GET /new — reserved as the "Add card" entry point; the Stripe Element
      # is embedded on the index page so new redirects back there.
      def new
        back_to_methods
      end

      # POST /setup_intent — creates a PSP SetupIntent and returns its
      # client_secret so the browser can confirm the card via Stripe.js.
      # Repeating it resumes the member's live unconfirmed setup; VaultCard caps
      # how many unconfirmed setups one member may hold.
      def setup_intent
        result = ::Payments::Activities::VaultCard.call(
          customer:   current_customer,
          user:       current_user,
          provider:   "stripe",
          return_url: member_payments_payment_methods_url(customer_id: current_customer_id)
        )
        render json: {
          client_secret:     result[:client_secret],
          payment_method_id: result[:payment_method].id
        }
      rescue StandardError => e
        Rails.logger.warn("[member.payment_methods.setup_intent] #{e.class}: #{e.message}")
        render json: { error: t("member.flash.payment_methods.setup_failed") },
               status: :unprocessable_entity
      end

      # POST /payment_methods — called by the Stripe.js confirm flow after the
      # SetupIntent succeeds. The PSP pushes the final card details (brand/last4/
      # exp) through the setup_intent.succeeded webhook, which backfills them.
      # This action only acknowledges a row that is confirmed or still awaiting
      # that webhook.
      def create
        psp_pm_id = params[:payment_method_id].to_s
        # Only acknowledge a row the webhook (or a prior confirm) already bound to
        # this PSP id. Never stamp client-supplied ids onto a pending: placeholder
        # — that would make a fake token chargeable before setup_intent.succeeded.
        confirmed = psp_pm_id.present? && scoped_methods.exists?(psp_payment_method_id: psp_pm_id)

        if confirmed || scoped_methods.pending.exists?
          back_to_methods notice: t("member.flash.payment_methods.saved")
        else
          back_to_methods alert: t("member.flash.payment_methods.confirm_failed")
        end
      end

      # DELETE /payment_methods/:id — detaches the PSP token (or cancels the
      # provider setup of an unconfirmed row) and soft-removes the vault row
      # only once the provider confirmed it; otherwise the card stays listed so
      # the member can retry. Guarded by set_payment_method which 404s for
      # records not belonging to this member in this tenant.
      def destroy
        if @payment_method.confirmed?
          ::Payments::Gateway.detach_token(customer: current_customer, payment_method: @payment_method)
        else
          ::Payments::Gateway.cancel_setup_intent(customer: current_customer, payment_method: @payment_method)
        end
        @payment_method.mark_removed!
        back_to_methods notice: t("member.flash.payment_methods.removed")
      rescue ::Payments::Errors::Error => e
        Rails.logger.warn("[member.payment_methods.destroy] removal failed: #{e.class}: #{e.message}")
        back_to_methods alert: t("member.flash.payment_methods.remove_failed")
      end

      private

      # Scope payment methods to the current tenant AND the current member.
      # customer_id scoping is provided by TenantScoped (.for_current_customer);
      # .for_user adds the user_id guard required by AGENTS.md member rules.
      def scoped_methods
        ::Payments::PaymentMethod
          .for_current_customer
          .for_user(current_user.id)
      end

      def set_payment_method
        @payment_method = scoped_methods.find(params[:id])
      end

      def back_to_methods(**flash)
        redirect_to member_payments_payment_methods_path(current_customer_id), **flash
      end

      def wallet_error_message(error, provider_name)
        t(WALLET_ERROR_FLASHES.fetch(error.class, "comp_payments.flash.wallet_setup_failed"), provider: provider_name)
      end

      def eligible_wallet_gateway
        key = params[:provider].to_s
        return if key.blank?

        ::Payments::RecurringGateways.for(current_customer)
                                     .find { |gateway| gateway.key.to_s == key && gateway.member_recurring_flow == :wallet }
      end

      def wallet_setup_method
        if params[:id].present?
          scoped_methods.find(params[:id])
        else
          scoped_methods.pending.where(provider: params[:provider]).order(created_at: :desc).first!
        end
      end

      def complete_wallet_setup
        payment_method = wallet_setup_method
        gateway = ::Payments::Gateways.find(payment_method.provider)
        raise ActiveRecord::RecordNotFound unless gateway&.member_recurring_flow == :wallet

        status = ::Payments::Activities::CompleteWalletSetup.call(
          customer: current_customer,
          user: current_user,
          payment_method: payment_method
        )
        render ::Payments::Member::WalletConfirmationComponent.new(
          payment_method: payment_method.reload,
          provider_name: gateway.display_name,
          status: status,
          confirm_url: confirmation_member_payments_payment_method_path(current_customer_id, payment_method),
          back_url: member_payments_payment_methods_path(current_customer_id)
        )
      rescue ::Payments::Errors::Error => e
        back_to_methods alert: wallet_error_message(
          e, ::Payments::Gateways.display_name_for(payment_method&.provider || params[:provider])
        )
      end

      def wallet_entries
        ::Payments::RecurringGateways.for(current_customer).filter_map do |gateway|
          next unless gateway.member_recurring_flow == :wallet

          {
            name: gateway.display_name,
            url: wallet_member_payments_payment_methods_path(current_customer_id, provider: gateway.key)
          }
        end
      end
    end
  end
end
