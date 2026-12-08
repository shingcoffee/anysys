# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::CanvasComponent, type: :component do
  include PageSkeletonsComponentHelpers

  def render_canvas(**opts)
    shell = opts.delete(:shell) || :public
    html = opts.delete(:html) || "<p class='form-body'>FORM</p>"
    success = opts.delete(:success_message)
    render_frame(layout: build_layout(key: "canvas", form_width: :wide, **opts),
                 shell: shell, success_message: success, html: html)
  end

  it "renders title, eyebrow, subtitle, highlights, intro, and note when present" do
    render_canvas(intro: [{ "type" => "paragraph", "text" => "A dense workspace." }])
    expect(page).to have_css("[data-page-skeleton='canvas'][data-page-skeleton-shell='public']")
    expect(page).to have_css("h1", text: "Your account")
    expect(page).to have_text("Join us")
    expect(page).to have_text("A few details.")
    expect(page).to have_text("Find records")
    expect(page).to have_text("A dense workspace.")
    expect(page).to have_text("We never share your email.")
    expect(page).to have_css(".form-body", text: "FORM")
  end

  it "hides optional chrome when blank" do
    render_canvas(eyebrow: nil, subtitle: nil, highlights: [], intro: [], note: nil, fields: [])
    expect(page).to have_css("h1", text: "Your account")
    expect(page).not_to have_text("Join us")
    expect(page).not_to have_text("Find records")
    expect(page).not_to have_text("We never share your email.")
    expect(page).not_to have_css("[data-page-skeleton-form-summary]")
  end

  it "shows field-count and duration chips when fields are present" do
    fields = [build_field(slug: "a", label: "Alpha"), build_field(slug: "b", label: "Beta")]
    render_canvas(fields: fields, highlights: [])
    expect(page).to have_text(I18n.t("comp_page_skeletons.summary.fields", count: 2))
    expect(page).to have_text(I18n.t("comp_page_skeletons.brand.duration", count: 1))
  end

  it "uses a wide workspace card" do
    render_canvas
    expect(page).to have_css(".max-w-6xl")
    expect(rendered_content).to include("xl:grid-cols-4")
  end

  it "renders in the member shell" do
    render_canvas(shell: :member)
    expect(page).to have_css("[data-page-skeleton-shell='member']")
    expect(page).to have_css(".rounded-2xl")
  end

  it "replaces the form with the success state" do
    render_canvas(success_message: "Saved", html: "<input id='c'>")
    expect(page).to have_css("[data-page-skeleton-success]")
    expect(page).not_to have_css("input#c")
  end
end
