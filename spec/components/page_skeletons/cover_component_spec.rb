# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::CoverComponent, type: :component do
  include PageSkeletonsComponentHelpers

  def render_cover(**opts)
    shell = opts.delete(:shell) || :public
    html = opts.delete(:html) || "<p class='form-body'>FORM</p>"
    success = opts.delete(:success_message)
    brand = opts.delete(:brand_name) { "Acme" }
    render_frame(layout: build_layout(key: "cover", form_width: :narrow, **opts),
                 shell: shell, success_message: success, html: html, brand_name: brand)
  end

  it "renders title, eyebrow, subtitle, highlights, intro, and note when present" do
    render_cover(intro: [{ "type" => "paragraph", "text" => "Sign in to continue." }])
    expect(page).to have_css("[data-page-skeleton='cover'][data-page-skeleton-shell='public']")
    expect(page).to have_css("h1", text: "Your account")
    expect(page).to have_text("Join us")
    expect(page).to have_text("A few details.")
    expect(page).to have_text("Find records")
    expect(page).to have_text("Sign in to continue.")
    expect(page).to have_text("We never share your email.")
    expect(page).to have_css(".form-body", text: "FORM")
  end

  it "hides optional chrome when blank" do
    render_cover(eyebrow: nil, subtitle: nil, highlights: [], intro: [], note: nil)
    expect(page).to have_css("h1", text: "Your account")
    expect(page).not_to have_text("Join us")
    expect(page).not_to have_text("Find records")
    expect(page).not_to have_text("We never share your email.")
  end

  it "uses a full-bleed aurora and a solid white card on public" do
    render_cover(shell: :public, brand_name: "Harbor")
    expect(page).to have_text("Harbor")
    expect(page).to have_css(".rounded-2xl.bg-white.shadow-float")
    expect(rendered_content).to include("overflow-hidden")
    expect(page).to have_css("[data-controller='user-menu']")
  end

  it "wraps the white card in a rounded brand panel in the member shell" do
    render_cover(shell: :member, brand_name: "Harbor")
    expect(page).to have_css("[data-page-skeleton-shell='member']")
    expect(page).to have_css(".rounded-2xl")
    expect(page).not_to have_css("[data-controller='user-menu']")
  end

  it "renders highlights as chips" do
    render_cover
    expect(page).to have_text("Find records")
    expect(rendered_content).to include("rounded-full")
  end

  it "replaces the form with the success state" do
    render_cover(success_message: "Welcome", html: "<input id='email'>")
    expect(page).to have_css("[data-page-skeleton-success]")
    expect(page).not_to have_css("input#email")
  end
end
