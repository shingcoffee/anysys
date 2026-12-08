# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::EditorialComponent, type: :component do
  include PageSkeletonsComponentHelpers

  def render_editorial(**opts)
    html = opts.delete(:html) || "<p>Reading copy.</p><h2>A section</h2>"
    success = opts.delete(:success_message)
    render_frame(layout: build_layout(key: "editorial", form_width: :wide, **opts),
                 success_message: success, html: html)
  end

  it "renders a serif headline and reading measure" do
    render_editorial
    expect(page).to have_css("h1.font-serif", text: "Your account")
    expect(page).to have_css("article.max-w-3xl")
    expect(rendered_content).to include("[&amp;_h2]:font-serif")
    expect(page).to have_text("Reading copy.")
  end

  it "renders title, eyebrow, subtitle, highlights, intro, and note when present" do
    render_editorial(intro: [{ "type" => "paragraph", "text" => "Lead paragraph." }])
    expect(page).to have_text("Join us")
    expect(page).to have_text("A few details.")
    expect(page).to have_text("Find records")
    expect(page).to have_text("Lead paragraph.")
    expect(page).to have_text("We never share your email.")
  end

  it "hides optional chrome when blank" do
    render_editorial(eyebrow: nil, subtitle: nil, highlights: [], intro: [], note: nil)
    expect(page).to have_css("h1", text: "Your account")
    expect(page).not_to have_text("Join us")
    expect(page).not_to have_text("Find records")
    expect(page).not_to have_text("We never share your email.")
  end

  it "replaces the article body with the success state" do
    render_editorial(success_message: "Posted", html: "<p id='policy'>Rules</p>")
    expect(page).to have_css("[data-page-skeleton-success]")
    expect(page).not_to have_css("p#policy")
  end


  it "scopes long-form styling to the form body so the header and highlights keep their type" do
    render_editorial
    expect(page).not_to have_css("article[class*='[&_p]']")
    expect(page).to have_css("article > div[class*='[&_p]:mt-4']", text: "Reading copy.")
  end

  it "puts the form on a light card only for dark backdrops" do
    render_editorial
    expect(page).not_to have_css("article > div.bg-white", text: "Reading copy.")

    render_editorial(style: build_style(backdrop: "midnight"))
    expect(page).to have_css("article > div.bg-white.text-slate-900", text: "Reading copy.")
    expect(page).to have_css("p.text-slate-100", text: "Find records")
  end
end
