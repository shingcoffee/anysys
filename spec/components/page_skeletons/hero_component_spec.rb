# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::HeroComponent, type: :component do
  include PageSkeletonsComponentHelpers

  def render_hero(**opts)
    shell = opts.delete(:shell) || :public
    html = opts.delete(:html) || "<p class='form-body'>FORM</p>"
    success = opts.delete(:success_message)
    render_frame(layout: build_layout(key: "hero", **opts),
                 shell: shell, success_message: success, html: html)
  end

  it "renders title, eyebrow, subtitle, highlights, intro, and note when present" do
    render_hero(intro: [{ "type" => "paragraph", "text" => "Tell us a bit more." }])
    expect(page).to have_css("[data-page-skeleton='hero'][data-page-skeleton-shell='public']")
    expect(page).to have_css("h1.text-white", text: "Your account")
    expect(page).to have_text("Join us")
    expect(page).to have_text("A few details.")
    expect(page).to have_text("Find records")
    expect(page).to have_text("Tell us a bit more.")
    expect(page).to have_text("We never share your email.")
    expect(page).to have_css(".form-body", text: "FORM")
  end

  it "hides optional chrome when blank" do
    render_hero(eyebrow: nil, subtitle: nil, highlights: [], intro: [], note: nil)
    expect(page).to have_css("h1", text: "Your account")
    expect(page).not_to have_text("Join us")
    expect(page).not_to have_text("Find records")
    expect(page).not_to have_text("We never share your email.")
  end

  it "overlaps the form card on the brand band" do
    render_hero(shell: :public, form_width: :regular)
    expect(rendered_content).to include("-mt-16")
    expect(rendered_content).to include("sm:-mt-24")
    expect(page).to have_css(".max-w-xl")
  end

  it "uses a rounded band in the member shell" do
    render_hero(shell: :member)
    expect(page).to have_css("[data-page-skeleton-shell='member']")
    expect(page).to have_css("section.rounded-2xl")
  end

  it "heads the form card by purpose" do
    render_hero(purpose: :sign_up)
    expect(page).to have_css("h2", text: I18n.t("comp_page_skeletons.form.heading.sign_up"))
  end

  it "replaces the form with the success state" do
    render_hero(success_message: "Saved", html: "<input id='name'>")
    expect(page).to have_css("[data-page-skeleton-success]")
    expect(page).not_to have_css("input#name")
  end
end
