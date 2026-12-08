# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::ClassicComponent, type: :component do
  include PageSkeletonsComponentHelpers

  def render_classic(**opts)
    shell = opts.delete(:shell) || :public
    html = opts.delete(:html) || "<p class='form-body'>FORM</p>"
    success = opts.delete(:success_message)
    restart = opts.delete(:restart_url)
    render_frame(layout: build_layout(key: "classic", **opts), shell: shell,
                 success_message: success, restart_url: restart, html: html)
  end

  it "renders title, eyebrow, subtitle, highlights, intro, and note when present" do
    render_classic(intro: [{ type: "paragraph", text: "Opening paragraph." }])
    expect(page).to have_css("h1", text: "Your account")
    expect(page).to have_text("Join us")
    expect(page).to have_text("A few details.")
    expect(page).to have_text("Find records")
    expect(page).to have_text("Opening paragraph.")
    expect(page).to have_text("We never share your email.")
    expect(page).to have_css(".form-body", text: "FORM")
  end

  it "hides optional chrome when blank" do
    render_classic(eyebrow: nil, subtitle: nil, highlights: [], intro: [], note: nil)
    expect(page).to have_css("h1", text: "Your account")
    expect(page).not_to have_text("Join us")
    expect(page).not_to have_text("Find records")
    expect(page).not_to have_text("We never share your email.")
  end

  it "applies form_width classes on the centred card" do
    render_classic(form_width: :narrow)
    expect(page).to have_css(".max-w-md")
    render_classic(form_width: :regular)
    expect(page).to have_css(".max-w-xl")
    render_classic(form_width: :wide)
    expect(page).to have_css(".max-w-3xl")
  end

  it "replaces the form with the success state" do
    render_classic(success_message: "Saved", html: "<textarea id='bio'>")
    expect(page).to have_css("[data-page-skeleton-success]")
    expect(page).not_to have_css("textarea#bio")
  end

  it "uses an icon tile header" do
    render_classic
    expect(page).to have_css("span.rounded-2xl svg[data-icon]")
  end
end
