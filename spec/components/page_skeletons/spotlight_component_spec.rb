# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::SpotlightComponent, type: :component do
  include PageSkeletonsComponentHelpers

  def render_spotlight(**layout_opts)
    opts = layout_opts.dup
    shell = opts.delete(:shell) || :public
    html = opts.delete(:html) || "<p class='form-body'>FORM</p>"
    success = opts.delete(:success_message)
    restart = opts.delete(:restart_url)
    render_frame(
      layout: build_layout(key: "spotlight", **opts),
      shell: shell,
      success_message: success,
      restart_url: restart,
      html: html
    )
  end

  it "heads the form card by purpose in both shells" do
    render_spotlight(purpose: :sign_up)
    expect(page).to have_css("h2", text: I18n.t("comp_page_skeletons.form.heading.sign_up"))

    render_spotlight(purpose: :update, shell: :member)
    expect(page).to have_css("h2", text: I18n.t("comp_page_skeletons.form.heading.update"))
  end

  it "stretches the member form card to the brand panel instead of a fixed width" do
    render_spotlight(shell: :member)

    expect(page).to have_css(".grid.items-stretch")
    expect(page).not_to have_css(".lg\\:min-h-\\[32rem\\]")
  end

  it "renders title, eyebrow, subtitle, highlights, intro, and note when present" do
    render_spotlight(
      intro: [{ "type" => "paragraph", "text" => "Hero copy from the form." }],
      html: "<button type='submit'>Go</button>"
    )
    expect(page).to have_css("h1", text: "Your account")
    expect(page).to have_text("Join us")
    expect(page).to have_text("A few details.")
    expect(page).to have_text("Find records")
    expect(page).to have_text("Hero copy from the form.")
    expect(page).to have_text("We never share your email.")
    expect(page).to have_css("button", text: "Go")
  end

  it "hides eyebrow, subtitle, highlights, intro, and note when blank" do
    render_spotlight(
      eyebrow: nil,
      subtitle: nil,
      highlights: [],
      intro: [],
      note: nil
    )
    expect(page).to have_css("h1", text: "Your account")
    expect(page).not_to have_text("Join us")
    expect(page).not_to have_text("A few details.")
    expect(page).not_to have_text("Find records")
    expect(page).not_to have_text("We never share your email.")
    expect(page).not_to have_css("ul[aria-label]")
  end

  it "uses max-w-md / max-w-xl / max-w-3xl for form_width" do
    render_spotlight(form_width: :narrow)
    expect(page).to have_css(".max-w-md")

    render_spotlight(form_width: :regular)
    expect(page).to have_css(".max-w-xl")

    render_spotlight(form_width: :wide)
    expect(page).to have_css(".max-w-3xl")
    expect(page).to have_css(".lg\\:grid-cols-12")
    expect(page).to have_css(".lg\\:sticky")
    expect(page).to have_css(".lg\\:h-screen")
  end

  it "keeps a 1/1 split for a regular public spotlight" do
    render_spotlight(form_width: :regular, shell: :public)
    expect(page).to have_css(".lg\\:grid-cols-2")
  end

  it "places two cards side by side in the member shell without a locale switcher" do
    render_spotlight(shell: :member)
    expect(page).to have_css(".lg\\:grid-cols-12")
    expect(page).to have_css(".rounded-2xl")
    expect(page).not_to have_css("[data-controller='user-menu']")
  end

  it "replaces the form with the success state" do
    render_spotlight(success_message: "Done", restart_url: "/r", html: "<input id='x'>")
    expect(page).to have_css("[data-page-skeleton-success]")
    expect(page).not_to have_css("input#x")
  end

  it "does not invent a member-card number or chip" do
    render_spotlight
    expect(page).not_to have_text("Member card")
    expect(page).not_to have_text("1840")
    expect(page).not_to have_text("••••")
  end
end
