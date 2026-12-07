# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::AuthShellComponent, type: :component do
  let(:customer) { create(:customer, name: "Acme") }

  it "renders the brand mark, customer name and heading above the form card" do
    render_inline(described_class.new(
      customer: customer, title: "Welcome back", subtitle: "Sign in to your account"
    )) { "<form>x</form>".html_safe }

    expect(page).to have_css("[data-shell='member-auth'].bg-neutral-50")
    expect(page).to have_css("header[data-pane='brand'].text-center [data-brand-mark] svg", visible: :all)
    expect(page).to have_css("header[data-pane='brand'] p", text: "Acme")
    expect(page).to have_css("header[data-pane='brand'] h1", text: "Welcome back")
    expect(page).to have_text("Sign in to your account")
  end

  it "wears the violet brand chrome" do
    chrome = Member::Chrome.new
    render_inline(described_class.new(customer: customer, title: "x", subtitle: "y")) { "x" }

    expect(page).to have_css(%(section[data-pane="form"][class="#{chrome.auth_card_class}"]))
    expect(page).to have_css(%([data-shell="member-auth"][class~="#{chrome.auth_canvas_class.split.last}"]))
    expect(page).to have_css(%(h1[class~="#{chrome.title_class.split.last}"]))
  end

  it "keeps the page plain: no decorative glow and no footer" do
    render_inline(described_class.new(customer: customer, title: "x", subtitle: "y")) { "x" }

    expect(page).not_to have_css("[data-shell='member-auth'] > [aria-hidden='true']", visible: :all)
    expect(page).not_to have_css("footer")
    expect(page).not_to have_text("©")
  end

  it "omits the subtitle when none is given" do
    render_inline(described_class.new(customer: customer, title: "Welcome back")) { "x" }

    expect(page).to have_css("header[data-pane='brand'] h1", text: "Welcome back")
    expect(page).not_to have_css("header[data-pane='brand'] h1 + p")
  end

  it "offers the member language switcher" do
    render_inline(described_class.new(customer: customer, title: "x", subtitle: "y")) { "x" }

    expect(page).to have_css("header a[hreflang='zh-CN']", visible: :all)
  end

  it "falls back to the generic product name when no customer is present" do
    render_inline(described_class.new(
      customer: nil, title: "Welcome back", subtitle: "Sign in to continue."
    )) { "<form>x</form>".html_safe }

    expect(page).to have_text(I18n.t("member.auth_shell.portal_name"))
  end

  it "does not render member-oriented highlight pills" do
    render_inline(described_class.new(
      customer: customer, title: "Welcome back", subtitle: "Sign in to continue."
    )) { "<form>x</form>".html_safe }

    expect(page).not_to have_text("Manage your profile")
    expect(page).not_to have_text("Track payments")
    expect(page).not_to have_text("Stay secure")
  end

  it "uses neither the saturated gradient hero nor a tinted paper background" do
    render_inline(described_class.new(
      customer: customer, title: "x", subtitle: "y"
    )) { "<form>x</form>".html_safe }

    expect(page).not_to have_css(".hero-member")
    expect(page).not_to have_css(".auth-brand-pane, .bg-member-paper, .bg-warm-sand")
  end

  it "renders the form content slot on the card below the header" do
    render_inline(described_class.new(
      customer: customer, title: "x", subtitle: "y"
    )) { "<form data-slot='form'></form>".html_safe }

    expect(page).to have_css("section[data-pane='form'].rounded-2xl form[data-slot='form']")
  end
end
