# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::TicketStatusBadgeComponent, type: :component do
  {
    open: [ "open", "bg-info-subtle", "help.status.open" ],
    pending: [ "pending reminder", "badge-warning", "common.status.pending" ],
    closed: [ "merged", "badge-default", "common.status.closed" ]
  }.each do |status, (state, css, label_key)|
    it "renders the #{status} badge for a #{state.inspect} ticket" do
      render_inline(described_class.new(ticket: build(:support_ticket, state: state)))

      expect(page).to have_css(".badge.#{css}", text: I18n.t(label_key))
    end
  end

  it "describes the same status as a page-header badge hash" do
    expect(described_class.badge_for(build(:support_ticket, state: "pending reminder")))
      .to eq(label: I18n.t("common.status.pending"), variant: :warning)
    expect(described_class.badge_for(build(:support_ticket, state: "open")))
      .to eq(label: I18n.t("help.status.open"), variant: :info)
  end
end
