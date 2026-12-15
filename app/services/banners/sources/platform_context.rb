# frozen_string_literal: true

module Banners
  module Sources
    class PlatformContext < Base
      class << self
        def key = :platform_context
        def position = 10

        def messages(context)
          return [] unless context.platform_owner_context?

          [
            build_message(
              severity: :warning,
              title: I18n.t("comp_platform.context_banner.platform_admin_mode"),
              body: I18n.t("banners.sources.platform_context.body", name: context.customer.name, id: context.customer.id),
              actions: [
                Action.new(
                  label: I18n.t("comp_platform.context_banner.return_to_platform"),
                  href: routes.admin_maintenance_platform_customer_context_path(Authentication::User::PLATFORM_CUSTOMER_ID),
                  primary: true,
                  turbo_method: :delete
                )
              ]
            )
          ]
        end
      end

      register!
    end
  end
end
