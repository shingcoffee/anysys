# frozen_string_literal: true

module Admin
  module Settings
    class MemberSourceListComponent < ApplicationComponent
      def initialize(rows:, source:, customer:)
        @rows, @source, @customer = rows, source, customer
      end

      attr_reader :rows, :source, :customer

      def tabs
        ::Member::Surfaces.sources.map do |source_class|
          key = source_class.key.to_s
          {
            id: key,
            label: t("settings_people.sources.#{key}.name"),
            path: "/#{customer.id}/admin/settings/member/sources/#{key}",
            active: source.key.to_s == key
          }
        end
      end
    end
  end
end
