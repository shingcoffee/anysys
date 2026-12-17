# frozen_string_literal: true

module Support
  class TicketStatusBadgeComponent < ApplicationComponent
    VARIANTS = { open: :info, pending: :warning, closed: :default }.freeze
    LABELS = { open: "help.status.open", pending: "common.status.pending", closed: "common.status.closed" }.freeze

    def initialize(ticket:)
      @status = ticket.status_key
    end

    def call
      render BadgeComponent.new(variant: VARIANTS.fetch(@status), size: :sm).with_content(t(LABELS.fetch(@status)))
    end
  end
end
