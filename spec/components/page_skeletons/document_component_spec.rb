# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::DocumentComponent, type: :component do
  include PageSkeletonsComponentHelpers

  let(:fields) do
    [
      build_field(slug: "first_name", label: "First name"),
      build_field(slug: "email", label: "Email", html_type: "email"),
      build_field(slug: "notes", label: "Notes")
    ]
  end

  def render_document(**opts)
    values = opts.delete(:values) || {}
    html = opts.delete(:html) || "<input id='edit-email'>"
    success = opts.delete(:success_message)
    fields = opts.delete(:fields) { self.fields }
    render_frame(
      layout: build_layout(key: "document", fields: fields, **opts),
      shell: :member,
      values: values,
      success_message: success,
      html: html
    )
  end

  it "renders title, eyebrow, subtitle, intro, and note when present" do
    render_document(intro: [{ "type" => "paragraph", "text" => "Locked to campus records." }])
    expect(page).to have_css("h1", text: "Your account")
    expect(page).to have_text("Join us")
    expect(page).to have_text("A few details.")
    expect(page).to have_text("Locked to campus records.")
    expect(page).to have_text("We never share your email.")
    expect(page).to have_css("input#edit-email")
  end

  it "lists scalar values in the summary and hides blank or compound values" do
    render_document(values: { "first_name" => "Maya", "email" => "maya@campus.edu", "notes" => "", extra: { a: 1 } })
    expect(page).to have_css("dt", text: "First name")
    expect(page).to have_css("dd", text: "Maya")
    expect(page).to have_css("dt", text: "Email")
    expect(page).to have_css("dd", text: "maya@campus.edu")
    expect(page).not_to have_text("Notes")
  end

  it "hides the summary card when nothing is present" do
    render_document(values: {})
    expect(page).not_to have_css("section[aria-label]")
    expect(page).not_to have_text("Summary")
  end

  it "hides optional chrome when blank" do
    render_document(eyebrow: nil, subtitle: nil, highlights: [], intro: [], note: nil, values: {})
    expect(page).to have_css("h1", text: "Your account")
    expect(page).not_to have_text("Join us")
    expect(page).not_to have_text("We never share your email.")
  end

  it "applies form_width on the edit card" do
    render_document(form_width: :narrow, values: { "email" => "a@b.c" })
    expect(page).to have_css(".max-w-md")
  end

  it "renders an initials tile from the title" do
    render_document(title: "Maya Chen", eyebrow: nil)
    expect(page).to have_text("MC")
  end

  it "replaces the edit form with the success state" do
    render_document(success_message: "Saved", html: "<input id='edit-email'>")
    expect(page).to have_css("[data-page-skeleton-success]")
    expect(page).not_to have_css("input#edit-email")
  end


  it "centres the public frame in a padded page container" do
    render_frame(layout: build_layout(key: "document", fields: fields), shell: :public, html: "<input id='edit-email'>")
    expect(page).to have_css("[data-page-skeleton='document'].min-h-screen > div.mx-auto.max-w-6xl.px-4")
    expect(page).to have_css("h1", text: "Your account")
  end

  it "lights the highlight text on a dark backdrop" do
    render_frame(layout: build_layout(key: "document", fields: fields, style: build_style(backdrop: "ink")), shell: :public)
    expect(page).to have_css("p.text-slate-100", text: "Find records")
  end
end
