# frozen_string_literal: true

module Support
  class TicketStatusBadgeComponent < ApplicationComponent
    VARIANTS = { open: :info, pending: :warning, closed: :default }.freeze
    LABELS = { open: "help.status.open", pending: "common.status.pending", closed: "common.status.closed" }.freeze

    # `{ label:, variant: }` for AdminPageComponent's inline title badges.
    def self.badge_for(ticket)
      status = ticket.status_key
      { label: I18n.t(LABELS.fetch(status)), variant: VARIANTS.fetch(status) }
    end

    def initialize(ticket:)
      @status = ticket.status_key
    end

    def call
      render BadgeComponent.new(variant: VARIANTS.fetch(@status), size: :sm).with_content(t(LABELS.fetch(@status)))
    end
  end
end
