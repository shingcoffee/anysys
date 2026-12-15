# frozen_string_literal: true

module Billing
  module Admin
    class CustomerPaymentMethodsComponent < PaymentMethodComponent
      def actionable?(payment_method)
        payment_method.status.in?(%w[active pending failed])
      end

      def readiness_key(payment_method)
        fact(readiness(payment_method), :reason_key).presence ||
          (ready?(payment_method) ? "settings_billing.payment_methods.readiness.active" :
            payment_method.status == "active" ? "settings_billing.payment_methods.mandate_unready" : "settings_billing.payment_methods.readiness.#{payment_method.status}")
      end

      def formatted_authorized_at(payment_method) = billing_date(payment_method.authorized_at)

      def active_methods
        rank_methods(payment_methods.select { |method| method.status == "active" }) do |method, index|
          [method.is_default ? 0 : 1, ready?(method) ? 0 : 1, index]
        end
      end

      def inactive_methods
        rank_methods(payment_methods.reject { |method| method.status == "active" }) do |method, index|
          [%w[pending failed removed].index(method.status) || 3, index]
        end
      end

      def inactive_methods_open?
        inactive_methods.any? { |method| method.status.in?(%w[pending failed]) }
      end

      def rank_methods(methods)
        methods.each_with_index.sort_by { |method, index| yield(method, index) }.map(&:first)
      end
      private :rank_methods

      def no_ready_methods?
        has_methods? && (pagination.nil? || fact(pagination, :total) == payment_methods.length) &&
          payment_methods.none? { |method| ready?(method) }
      end

      def add_modal_open?
        authorization.present? || (form.present? && form_errors.any?)
      end

      def catalog_root_controller
        has_methods? && has_providers? ? "payment-method modal-dialog" : "payment-method"
      end
    end
  end
end
