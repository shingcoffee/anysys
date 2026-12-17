# frozen_string_literal: true

require "rails_helper"

RSpec.describe Banners::BannerComponent, type: :component do
  let(:dismiss_url) { "/12345678/admin/banner_dismissals" }
  let(:current_path) { "/12345678/admin/dashboard" }

  def build_message(**overrides)
    Banners::Message.new(**{
      key: "platform_announcements-42",
      source: :platform_announcements,
      severity: :info,
      title: "Scheduled maintenance",
      body: "We will be down tonight.",
      actions: [],
      dismissal: nil
    }.merge(overrides))
  end

  def render_banner(message: build_message, dismiss_url: self.dismiss_url, current_path: self.current_path)
    render_inline described_class.new(message: message, dismiss_url: dismiss_url, current_path: current_path)
  end

  describe "severity chrome" do
    def strip
      page.find("[id^='app-banner-']")
    end

    def icon_svg
      page.find("[id^='app-banner-'] svg")
    end

    it "applies critical classes, alert role, and the solid error icon" do
      render_banner(message: build_message(severity: :critical))

      expect(strip[:class].split).to include("border-b", "border-danger/25", "bg-danger-subtle")
      expect(strip[:role]).to eq("alert")
      expect(icon_svg[:class].split).to include("text-danger")
      expect(icon_svg[:fill]).to eq("currentColor")
      expect(icon_svg.native["viewbox"]).to eq("0 0 20 20")
      expect(icon_svg.find("path")[:d]).to eq(AlertComponent::TYPES[:error][:icon_path])
    end

    it "applies warning classes, status role, and the solid warning icon" do
      render_banner(message: build_message(severity: :warning))

      expect(strip[:class].split).to include("border-b", "border-warning/25", "bg-warning-subtle")
      expect(strip[:role]).to eq("status")
      expect(icon_svg[:class].split).to include("text-warning")
      expect(icon_svg[:fill]).to eq("currentColor")
      expect(icon_svg.native["viewbox"]).to eq("0 0 20 20")
      expect(icon_svg.find("path")[:d]).to eq(AlertComponent::TYPES[:warning][:icon_path])
    end

    it "applies info classes, status role, and the solid info icon" do
      render_banner(message: build_message(severity: :info))

      expect(strip[:class].split).to include("border-b", "border-info/25", "bg-info-subtle")
      expect(strip[:role]).to eq("status")
      expect(icon_svg[:class].split).to include("text-info")
      expect(icon_svg[:fill]).to eq("currentColor")
      expect(icon_svg.native["viewbox"]).to eq("0 0 20 20")
      expect(icon_svg.find("path")[:d]).to eq(AlertComponent::TYPES[:info][:icon_path])
    end

    it "applies promotion classes, status role, and the outline sparkles icon" do
      render_banner(message: build_message(severity: :promotion))

      expect(strip[:class].split).to include("border-b", "border-accent/25", "bg-accent-subtle")
      expect(strip[:role]).to eq("status")
      expect(icon_svg[:class].split).to include("text-accent")
      expect(icon_svg[:fill]).to eq("none")
      expect(icon_svg.native["viewbox"]).to eq("0 0 24 24")
      expect(icon_svg.find("path")[:d]).to eq(described_class::SPARKLES_ICON_PATH)
    end

    it "hides the decorative icon from assistive technology" do
      render_banner

      expect(icon_svg["aria-hidden"]).to eq("true")
    end
  end

  it "aligns the banner content with the topbar gutters" do
    render_banner

    content = page.find("[id^='app-banner-'] > div")
    expect(content[:class].split).to include("mx-auto", "max-w-[1920px]", "px-4", "sm:px-6", "lg:px-8")
  end

  it "omits the title paragraph when title is nil" do
    render_banner(message: build_message(title: nil, body: "Body only"))

    expect(page).to have_text("Body only")
    expect(page).not_to have_css("p.text-sm.font-semibold")
    expect(page).to have_css("p[data-text-expand-target='clamped']", count: 1)
  end

  it "wires text-expand on the strip with title and body limits" do
    render_banner

    expect(page).to have_css("[data-controller='text-expand'][data-action*='text-expand#toggle']")
    expect(page).to have_css(
      "[data-text-expand-target='clamped'][data-limit='#{described_class::TITLE_LIMIT}']",
      text: "Scheduled maintenance"
    )
    expect(page).to have_css(
      "[data-text-expand-target='clamped'][data-limit='#{described_class::BODY_LIMIT}']",
      text: "We will be down tonight."
    )
  end

  it "sets a stable DOM id and source/severity data attributes" do
    render_banner(message: build_message(key: "platform_announcements-42", source: :platform_announcements, severity: :warning))

    expect(page).to have_css("#app-banner-platform_announcements-42[data-banner-source='platform_announcements'][data-banner-severity='warning']")
  end

  it "renders a primary action as a button-styled link" do
    action = Banners::Action.new(label: "Compare plans", href: "/plans", primary: true)
    render_banner(message: build_message(actions: [action]))

    expect(page).to have_link("Compare plans", href: "/plans")
    expect(page).to have_css("a.btn.btn-primary.px-3.whitespace-nowrap", text: "Compare plans")
  end

  it "renders a non-primary action as a quiet link" do
    action = Banners::Action.new(label: "Learn more", href: "https://status.example.com")
    render_banner(message: build_message(actions: [action]))

    expect(page).to have_link("Learn more", href: "https://status.example.com")
    link = page.find("a", text: "Learn more")
    expect(link[:class]).to include("text-accent-text", "hover:underline")
    expect(link[:class]).not_to include("btn-primary")
  end

  it "opens an external action in a new tab with a safe rel" do
    action = Banners::Action.new(label: "Learn more", href: "https://status.example.com", external: true)
    render_banner(message: build_message(actions: [action]))

    expect(page).to have_css('a[target="_blank"][rel="noopener noreferrer"]', text: "Learn more")
  end

  it "sends a turbo_method on the action link" do
    action = Banners::Action.new(label: "Return to Platform", href: "/exit", turbo_method: :delete)
    render_banner(message: build_message(actions: [action]))

    expect(page).to have_css('a[data-turbo-method="delete"]', text: "Return to Platform")
  end

  it "posts a dismiss form with key, path, and the dismissal aria-label" do
    message = build_message(
      key: "platform_announcements-42",
      dismissal: Banners::Dismissal.new(label: "Dismiss announcement: Scheduled maintenance")
    )
    render_banner(message: message)

    expect(page).to have_css("form[action='#{dismiss_url}']")
    expect(page).to have_field("key", type: :hidden, with: "platform_announcements-42")
    expect(page).to have_field("path", type: :hidden, with: current_path)
    expect(page).to have_css("button.icon-button.size-8[aria-label='Dismiss announcement: Scheduled maintenance']")
  end

  it "omits the dismiss form when the message is not dismissible" do
    render_banner(message: build_message(dismissal: nil, actions: [
      Banners::Action.new(label: "Compare plans", href: "/plans", primary: true)
    ]))

    expect(page).to have_link("Compare plans")
    expect(page).not_to have_css("form")
    expect(page).not_to have_css("button.icon-button")
  end

  it "escapes HTML in the title so a script tag renders as text" do
    render_banner(message: build_message(title: "<script>alert(1)</script>", body: "<b>bold</b>"))

    expect(page).to have_text("<script>alert(1)</script>")
    expect(page).to have_text("<b>bold</b>")
    expect(page).not_to have_css("script")
    expect(page).not_to have_css("b")
  end
end
