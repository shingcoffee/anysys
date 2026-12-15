# frozen_string_literal: true

module Banners
  module Sources
    class PlatformAnnouncements < Base
      class << self
        def key = :platform_announcements
        def position = 20

        def messages(context)
          user = context.user
          return [] unless user&.admin? || user&.platform_owner?

          ::PlatformAnnouncements::Resolver.for_customer(
            context.customer.id,
            dismissed_ids: dismissed_suffixes(context),
            now: context.now
          ).map { |announcement| message_for(announcement) }
        end

        private

        def message_for(announcement)
          actions = if announcement.link_url.present?
            [
              Action.new(
                label: I18n.t("comp_platform.announcement_banner.learn_more"),
                href: announcement.link_url,
                external: true
              )
            ]
          else
            []
          end

          build_message(
            announcement.id,
            severity: announcement.severity,
            title: announcement.title,
            body: announcement.body_for(I18n.locale),
            actions: actions,
            dismissal: Dismissal.new(
              label: I18n.t("comp_platform.announcement_banner.dismiss_titled", title: announcement.title)
            )
          )
        end
      end

      register!
    end
  end
end
