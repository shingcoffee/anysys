# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::MinimalComponent, type: :component do
  include PageSkeletonsComponentHelpers

  def render_minimal(**opts)
    shell = opts.delete(:shell) || :public
    html = opts.delete(:html) || "<p class='form-body'>FORM</p>"
    success = opts.delete(:success_message)
    render_frame(layout: build_layout(key: "minimal", form_width: :narrow, **opts),
                 shell: shell, success_message: success, html: html)
  end

  it "renders title, eyebrow, subtitle, highlights, intro, and note when present" do
    render_minimal(intro: [{ "type" => "paragraph", "text" => "Just an email." }])
    expect(page).to have_css("[data-page-skeleton='minimal'][data-page-skeleton-shell='public']")
    expect(page).to have_css("h1", text: "Your account")
    expect(page).to have_text("Join us")
    expect(page).to have_text("A few details.")
    expect(page).to have_text("Find records")
    expect(page).to have_text("Just an email.")
    expect(page).to have_text("We never share your email.")
    expect(page).to have_css(".form-body", text: "FORM")
  end

  it "hides optional chrome when blank" do
    render_minimal(eyebrow: nil, subtitle: nil, highlights: [], intro: [], note: nil)
    expect(page).to have_css("h1", text: "Your account")
    expect(page).not_to have_text("Join us")
    expect(page).not_to have_text("Find records")
    expect(page).not_to have_text("We never share your email.")
  end

  it "centres a chrome-free public column" do
    render_minimal(shell: :public)
    expect(page).to have_css(".max-w-md")
    expect(page).to have_css("h1.text-3xl")
    expect(rendered_content).to include("ring-1")
  end

  it "uses a compact card in the member shell" do
    render_minimal(shell: :member)
    expect(page).to have_css("[data-page-skeleton-shell='member']")
    expect(page).to have_css(".max-w-lg")
    expect(page).to have_css(".rounded-2xl")
  end

  it "replaces the form with the success state" do
    render_minimal(success_message: "Saved", html: "<input id='email'>")
    expect(page).to have_css("[data-page-skeleton-success]")
    expect(page).not_to have_css("input#email")
  end
end
