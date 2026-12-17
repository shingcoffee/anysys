# frozen_string_literal: true

module Billing
  # Once a tenant's free access has ended (Billing::Entitlements reason
  # :free_trial_ended), its admins can still sign in, but every admin URL sends
  # them to the subscription page until a paid plan is active.
  #
  # Runs after RouteAuthorization and EnforcesMfa, so only an authenticated,
  # authorized and MFA-verified admin reaches it. The platform owner is never
  # held back, and members are unaffected.
  module EnforcesPaidAccess
    extend ActiveSupport::Concern

    # Purchase flow, the shell chrome the billing page loads, and Help &
    # Support, so a locked-out admin can still reach the platform team.
    EXEMPT_CONTROLLER_PREFIXES = %w[
      admin/settings/billing/
      admin/banners
      admin/banner_dismissals
      admin/platform_announcement_reads
      admin/support_ticket # tickets, messages, closures, attachments, reads
      admin/help
    ].freeze

    included do
      before_action :enforce_paid_access!, if: :paid_access_gate_applies?
    end

    private

    def enforce_paid_access!
      return unless ::Billing::Entitlements.for(customer: current_customer).reason == :free_trial_ended

      target = admin_settings_billing_subscription_path(current_customer.id)
      respond_to do |format|
        format.html { redirect_to target, alert: t("admin_settings.flash.billing.free_trial_ended") }
        format.json { render json: { error: "payment_required", location: target }, status: :payment_required }
        format.any  { head :payment_required }
      end
    end

    def paid_access_gate_applies?
      user_signed_in? && admin_path? && current_customer && !current_user.platform_owner? &&
        EXEMPT_CONTROLLER_PREFIXES.none? { |prefix| controller_path.start_with?(prefix) }
    end
  end
end
