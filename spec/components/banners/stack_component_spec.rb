# frozen_string_literal: true

require "rails_helper"

RSpec.describe Banners::StackComponent, type: :component do
  include Rails.application.routes.url_helpers

  let(:customer) { create(:customer) }
  let(:user) { create(:user, :admin, customer: customer) }
  let(:request_path) { "/#{customer.id}/admin/dashboard" }

  def build_context(user: self.user, customer: self.customer, request_path: self.request_path)
    Banners::Context.for_request(user: user, customer: customer, request_path: request_path)
  end

  def build_message(**overrides)
    Banners::Message.new(**{
      key: "platform_announcements-1",
      source: :platform_announcements,
      severity: :info,
      title: nil,
      body: "Notice",
      actions: [],
      dismissal: Banners::Dismissal.new(label: "Dismiss notice")
    }.merge(overrides))
  end

  before do
    allow(Banners::Resolver).to receive(:call).and_return([])
  end

  it "does not render when the context is not a viewer" do
    render_inline described_class.new(context: build_context(user: nil))

    expect(page.native.inner_html).to be_empty
  end

  it "renders the empty #app-banners frame when there are no messages" do
    render_inline described_class.new(context: build_context)

    expect(page).to have_css("turbo-frame##{described_class::DOM_ID}.flex.w-full.flex-col[aria-live='polite']")
    expect(page).not_to have_css("[id^='app-banner-']")
  end

  it "targets the whole page so banner links and actions leave the frame" do
    render_inline described_class.new(context: build_context)

    expect(page).to have_css("turbo-frame##{described_class::DOM_ID}[target='_top']")
  end

  describe ".refresh_frame" do
    it "is an empty frame that lazily loads the customer's stack" do
      html = Nokogiri::HTML.fragment(described_class.refresh_frame(customer_id: customer.id))
      frame = html.at_css("turbo-frame##{described_class::DOM_ID}")

      expect(frame["src"]).to eq(admin_banners_path(customer.id))
      expect(frame["target"]).to eq("_top")
      expect(frame["class"]).to eq(described_class::FRAME_CLASS)
      expect(frame["aria-live"]).to eq("polite")
      expect(frame.children).to be_empty
    end
  end

  it "renders messages in the order given by the resolver" do
    first = build_message(key: "src-a", body: "Alpha")
    second = build_message(key: "src-b", body: "Beta")
    allow(Banners::Resolver).to receive(:call).and_return([first, second])

    render_inline described_class.new(context: build_context)

    expect(page.all("[id^='app-banner-']").map { |node| node[:id] }).to eq(%w[app-banner-src-a app-banner-src-b])
    expect(page).to have_text("Alpha")
    expect(page).to have_text("Beta")
  end

  it "posts dismissals to the context customer's dismissals path with the request path" do
    message = build_message(key: "platform_announcements-9", body: "Live notice")
    allow(Banners::Resolver).to receive(:call).and_return([message])
    context = build_context

    render_inline described_class.new(context: context)

    expect(page).to have_css("form[action='#{admin_banner_dismissals_path(customer.id)}']")
    expect(page).to have_field("key", type: :hidden, with: "platform_announcements-9")
    expect(page).to have_field("path", type: :hidden, with: request_path)
  end
end
