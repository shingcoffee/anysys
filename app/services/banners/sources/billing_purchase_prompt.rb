# frozen_string_literal: true

module Banners
  module Sources
    class BillingPurchasePrompt < Base
      class << self
        def key = :billing_purchase_prompt
        def position = 30

        def messages(context)
          user = context.user
          customer = context.customer
          return [] unless user&.admin? && customer && user.customer_id == customer.id
          return [] if on_billing_settings?(context, customer)

          prompt = Billing::PurchasePrompt.for(customer: customer, at: context.now)
          return [] unless prompt

          case prompt.kind
          when :free_plan then [ free_plan_message(prompt, customer) ]
          else [ unpaid_message(prompt, customer) ]
          end
        end

        private

        def on_billing_settings?(context, customer)
          path = context.request_path
          path.present? && path.start_with?(routes.admin_settings_billing_path(customer.id))
        end

        def free_plan_message(prompt, customer)
          build_message(
            "free_plan",
            severity: :promotion,
            title: I18n.t("comp_billing.purchase_prompt.free_plan.title", plan: plan_label(prompt)),
            body: I18n.t("comp_billing.purchase_prompt.free_plan.body"),
            actions: [
              Action.new(
                label: I18n.t("comp_billing.plan_comparison.compare_plans"),
                href: routes.admin_settings_billing_subscription_path(customer.id),
                primary: true
              )
            ],
            dismissal: Dismissal.new(
              label: I18n.t("comp_billing.purchase_prompt.free_plan.dismiss"),
              ttl: 7.days
            )
          )
        end

        def unpaid_message(prompt, customer)
          build_message(
            "unpaid_invoice",
            severity: prompt.overdue ? :critical : :warning,
            title: unpaid_title(prompt),
            body: unpaid_body(prompt),
            actions: [ unpaid_action(prompt, customer) ]
          )
        end

        def unpaid_title(prompt)
          if prompt.invoice_count == 1
            I18n.t(
              "comp_billing.purchase_prompt.unpaid_invoice.#{prompt.overdue ? "title_single_overdue" : "title_single"}",
              number: prompt.invoice_number
            )
          else
            I18n.t(
              "comp_billing.purchase_prompt.unpaid_invoice.#{prompt.overdue ? "title_multiple_overdue" : "title_multiple"}",
              count: prompt.invoice_count
            )
          end
        end

        def unpaid_body(prompt)
          I18n.t(
            "comp_billing.purchase_prompt.unpaid_invoice.body.#{prompt.reason}",
            amount: outstanding_amount(prompt),
            deadline: prompt.access_deadline && I18n.l(prompt.access_deadline.to_date, format: :long),
            plan: plan_label(prompt)
          )
        end

        def unpaid_action(prompt, customer)
          if prompt.invoice_id.present?
            href = if prompt.reason == :activate
              routes.admin_settings_billing_checkout_path(customer.id, prompt.invoice_id)
            else
              routes.admin_settings_billing_invoice_path(customer.id, prompt.invoice_id)
            end
            Action.new(label: I18n.t("comp_billing.invoice_detail.pay_invoice"), href: href, primary: true)
          else
            Action.new(
              label: I18n.t("settings_billing.subscription.overview.view_invoices"),
              href: routes.admin_settings_billing_invoices_path(customer.id),
              primary: true
            )
          end
        end

        def plan_label(prompt)
          if prompt.kind == :free_plan
            prompt.plan_name.presence || I18n.t("comp_billing.standard_plans.free.name")
          else
            prompt.plan_name.presence || I18n.t("comp_billing.purchase_prompt.plan_fallback")
          end
        end

        def outstanding_amount(prompt)
          prompt.outstanding.map { |row|
            I18n.t(
              "comp_billing.money",
              amount: Billing::CurrencyResolver.format(row[:total_cents], row[:currency]),
              currency: row[:currency]
            )
          }.to_sentence
        end
      end

      register!
    end
  end
end
