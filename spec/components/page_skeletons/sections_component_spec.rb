# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::SectionsComponent, type: :component do
  include PageSkeletonsComponentHelpers

  let(:two_sections) do
    [
      build_section(anchor: "page-section-contact", title: "Contact"),
      build_section(anchor: "page-section-details", title: "Details")
    ]
  end

  def render_sections(**opts)
    shell = opts.delete(:shell) || :public
    html = opts.delete(:html) || "<p class='form-body'>FORM</p>"
    success = opts.delete(:success_message)
    sections = opts.delete(:sections) { two_sections }
    profile = opts.delete(:profile) { build_profile(fields: opts[:fields] || [], sections: sections) }
    render_frame(layout: build_layout(key: "sections", profile: profile, **opts),
                 shell: shell, success_message: success, html: html)
  end

  it "renders title, eyebrow, subtitle, highlights, intro, and note when present" do
    render_sections(intro: [{ "type" => "paragraph", "text" => "Fill each section." }])
    expect(page).to have_css("[data-page-skeleton='sections'][data-page-skeleton-shell='public']")
    expect(page).to have_css("h1", text: "Your account")
    expect(page).to have_text("Join us")
    expect(page).to have_text("A few details.")
    expect(page).to have_text("Find records")
    expect(page).to have_text("Fill each section.")
    expect(page).to have_text("We never share your email.")
    expect(page).to have_css(".form-body", text: "FORM")
  end

  it "hides optional chrome when blank" do
    render_sections(eyebrow: nil, subtitle: nil, highlights: [], intro: [], note: nil, sections: two_sections)
    expect(page).to have_css("h1", text: "Your account")
    expect(page).not_to have_text("Join us")
    expect(page).not_to have_text("Find records")
    expect(page).not_to have_text("We never share your email.")
  end

  it "renders rail and chip indexes when there are two or more sections" do
    render_sections
    expect(page).to have_css("[data-page-skeleton-section-index='rail']")
    expect(page).to have_css("[data-page-skeleton-section-index='chips']")
    expect(page).to have_link("Contact", href: "#page-section-contact")
    expect(rendered_content).to include("lg:col-span-3")
    expect(rendered_content).to include("lg:col-span-9")
  end

  it "hides the index when there are fewer than two sections" do
    render_sections(sections: [build_section])
    expect(page).not_to have_css("[data-page-skeleton-section-index]")
    expect(rendered_content).not_to include("lg:col-span-3")
  end

  it "renders in the member shell" do
    render_sections(shell: :member)
    expect(page).to have_css("[data-page-skeleton-shell='member']")
  end

  it "replaces the form with the success state" do
    render_sections(success_message: "Saved", html: "<input id='s'>")
    expect(page).to have_css("[data-page-skeleton-success]")
    expect(page).not_to have_css("input#s")
  end
end
