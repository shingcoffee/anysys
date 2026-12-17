# frozen_string_literal: true

require "rails_helper"

RSpec.describe SupportTicket, type: :model do
  it "exposes closed states and retention" do
    expect(described_class::CLOSED_STATES).to eq(%w[closed merged])
    expect(described_class::HISTORY_RETENTION).to eq(7.days)
  end

  it "is open by default from the factory" do
    ticket = create(:support_ticket)
    expect(ticket).to be_open
    expect(ticket).not_to be_closed
    expect(ticket).not_to be_pending
    expect(ticket.status_key).to eq(:open)
  end

  it "treats pending reminder and pending close as pending" do
    reminder = create(:support_ticket, state: "pending reminder")
    closing = create(:support_ticket, state: "pending close")
    expect(reminder).to be_pending
    expect(reminder.status_key).to eq(:pending)
    expect(closing).to be_pending
    expect(closing.status_key).to eq(:pending)
  end

  it "treats closed and merged as closed" do
    closed = create(:support_ticket, :closed)
    merged = create(:support_ticket, :merged)
    expect(closed).to be_closed
    expect(closed.status_key).to eq(:closed)
    expect(merged).to be_closed
    expect(merged.status_key).to eq(:closed)
  end

  describe ".newest_first" do
    it "orders by last_article_at then id descending" do
      older = create(:support_ticket, last_article_at: 2.hours.ago)
      newer = create(:support_ticket, last_article_at: 1.hour.ago)
      expect(described_class.newest_first).to eq([ newer, older ])
    end
  end

  describe ".inbox_visible" do
    let(:now) { Time.zone.parse("2026-08-31 12:00:00") }

    it "includes open and pending tickets regardless of age" do
      old = create(:support_ticket, last_article_at: now - 30.days)
      pending = create(:support_ticket, :pending, last_article_at: now - 30.days)
      expect(described_class.inbox_visible(now)).to include(old, pending)
    end

    it "includes recently closed tickets" do
      recent = create(:support_ticket, :closed, last_article_at: now - 2.days)
      expect(described_class.inbox_visible(now)).to include(recent)
    end

    it "hides closed tickets older than 7 days" do
      aged = create(:support_ticket, :closed, last_article_at: now - 8.days)
      expect(described_class.inbox_visible(now)).not_to include(aged)
    end
  end

  describe "#unread_for?" do
    it "is unread when an agent article exists and the viewer has no cursor" do
      ticket = create(:support_ticket, :with_agent_reply)
      expect(ticket.unread_for?(ticket.user)).to be true
    end

    it "is read when there is no agent article" do
      ticket = create(:support_ticket)
      expect(ticket.unread_for?(ticket.user)).to be false
    end

    it "is read after the viewer records a cursor newer than the agent article" do
      ticket = create(:support_ticket, last_agent_article_at: 2.minutes.ago)
      SupportTicketRead.record!(support_ticket: ticket, user_id: ticket.user_id)
      expect(ticket.unread_for?(ticket.user)).to be false
    end

    it "becomes unread when the agent article is newer than the cursor" do
      ticket = create(:support_ticket, last_agent_article_at: 2.minutes.ago)
      SupportTicketRead.record!(support_ticket: ticket, user_id: ticket.user_id)
      ticket.update!(last_agent_article_at: Time.current)
      expect(ticket.unread_for?(ticket.user)).to be true
    end
  end

  describe ".unread_for" do
    it "matches #unread_for? for each viewer's own cursor" do
      ticket = create(:support_ticket, last_agent_article_at: 2.minutes.ago)
      colleague = create(:user, :admin, customer: ticket.customer)
      no_reply = create(:support_ticket, customer: ticket.customer)
      stale = create(:support_ticket, customer: ticket.customer, last_agent_article_at: 1.minute.ago)
      SupportTicketRead.record!(support_ticket: ticket, user_id: ticket.user_id)
      SupportTicketRead.record!(support_ticket: stale, user_id: ticket.user_id)
      stale.update!(last_agent_article_at: 1.minute.from_now)

      expect(described_class.unread_for(ticket.user)).to contain_exactly(stale)
      expect(described_class.unread_for(colleague)).to contain_exactly(ticket, stale)
      expect(described_class.unread_for(colleague)).not_to include(no_reply)
    end
  end
end
