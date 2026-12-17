# frozen_string_literal: true

require "rails_helper"

RSpec.describe Notifications::Inbox do
  let(:customer) { create(:customer, name: "Acme") }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:peer) { create(:user, :admin, customer: customer) }
  let(:owner) { find_or_create_platform_owner }

  def items_for(user, customer_id: customer.id)
    described_class.for_viewer(user: user, customer_id: customer_id)
  end

  it "includes a live announcement for a tenant admin" do
    create(:platform_announcement, :published, title: "Maintenance")
    kinds = items_for(admin).map(&:kind)
    expect(kinds).to include(:announcement)
  end

  it "includes every ticket of the viewer's customer and not another tenant's" do
    mine = create(:support_ticket, customer: customer, user: admin, title: "Mine")
    create(:support_ticket, customer: customer, user: peer, title: "Peer's")
    other = create(:customer)
    other_admin = create(:user, :admin, customer: other)
    create(:support_ticket, customer: other, user: other_admin, title: "Theirs")

    titles = items_for(admin).select { |i| i.kind == :support_ticket }.map(&:title)
    expect(titles).to contain_exactly("Mine", "Peer's")
    expect(items_for(admin).find { |i| i.kind == :support_ticket && i.id == mine.id }.href)
      .to eq("/#{customer.id}/admin/support_tickets/#{mine.id}")
  end

  it "shows no tickets to the platform owner" do
    create(:support_ticket, customer: customer, user: admin, title: "From Acme")

    items = items_for(owner, customer_id: Authentication::User::PLATFORM_CUSTOMER_ID)
    expect(items.select { |i| i.kind == :support_ticket }).to be_empty
  end

  it "marks a ticket unread only after a public agent article" do
    ticket = create(:support_ticket, :with_agent_reply, customer: customer, user: admin)
    item = items_for(admin).find { |i| i.kind == :support_ticket && i.id == ticket.id }
    expect(item.unread).to be true

    SupportTicketRead.record!(support_ticket: ticket, user_id: admin.id)
    item = items_for(admin).find { |i| i.kind == :support_ticket && i.id == ticket.id }
    expect(item.unread).to be false
  end

  it "finds any inbox-visible ticket of the customer, including a peer's" do
    mine = create(:support_ticket, customer: customer, user: admin)
    theirs = create(:support_ticket, customer: customer, user: peer)
    inbox = described_class.new(user: admin, customer_id: customer.id)

    expect(inbox.visible_support_ticket(mine.id)).to eq(mine)
    expect(inbox.visible_support_ticket(theirs.id)).to eq(theirs)
    expect(inbox.thread_path_for(mine)).to eq("/#{customer.id}/admin/support_tickets/#{mine.id}")
  end

  it "does not let the platform owner find tenant tickets via the inbox" do
    ticket = create(:support_ticket, customer: customer, user: admin)
    inbox = described_class.new(
      user: owner, customer_id: Authentication::User::PLATFORM_CUSTOMER_ID
    )

    expect(inbox.visible_support_ticket(ticket.id)).to be_nil
  end

  it "orders unread items by recency" do
    older = create(:platform_announcement, :published, title: "Older unread")
    ticket = create(:support_ticket, :with_agent_reply, customer: customer, user: admin, title: "Newer ticket")
    older.update_column(:created_at, 2.days.ago)
    ticket.update_column(:last_article_at, 1.hour.ago)

    titles = items_for(admin).map(&:title)
    expect(titles.first(2)).to eq([ "Newer ticket", "Older unread" ])
  end
end
