# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::SidebarComponent, type: :component do
  include PageSkeletonsComponentHelpers

  def render_sidebar(**opts)
    shell = opts.delete(:shell) || :public
    html = opts.delete(:html) || "<p class='form-body'>FORM</p>"
    success = opts.delete(:success_message)
    render_frame(layout: build_layout(key: "sidebar", **opts),
                 shell: shell, success_message: success, html: html)
  end

  it "renders title, eyebrow, subtitle, highlights, intro, and note when present" do
    render_sidebar(intro: [{ "type" => "heading", "text" => "About you" }])
    expect(page).to have_css("[data-page-skeleton='sidebar'][data-page-skeleton-shell='public']")
    expect(page).to have_css("h1", text: "Your account")
    expect(page).to have_text("Join us")
    expect(page).to have_text("A few details.")
    expect(page).to have_text("Find records")
    expect(page).to have_text("About you")
    expect(page).to have_text("We never share your email.")
    expect(page).to have_css(".form-body", text: "FORM")
  end

  it "hides optional chrome when blank" do
    render_sidebar(eyebrow: nil, subtitle: nil, highlights: [], intro: [], note: nil, fields: [])
    expect(page).to have_css("h1", text: "Your account")
    expect(page).not_to have_text("Join us")
    expect(page).not_to have_text("Find records")
    expect(page).not_to have_text("We never share your email.")
    expect(page).not_to have_css("[data-page-skeleton-sidebar-aside]")
  end

  it "keeps a sticky aside with highlights, summary, and note" do
    fields = [build_field(slug: "email", label: "Email"), build_field(slug: "name", label: "Name")]
    render_sidebar(fields: fields)
    expect(page).to have_css("[data-page-skeleton-sidebar-aside]")
    expect(rendered_content).to include("lg:sticky")
    expect(rendered_content).to include("lg:col-span-4")
    expect(rendered_content).to include("lg:col-span-8")
    expect(page).to have_text(I18n.t("comp_page_skeletons.brand.asks"))
    expect(page).to have_text("Email")
  end

  it "spans the form full width when the aside is empty" do
    render_sidebar(highlights: [], note: nil, fields: [])
    expect(page).not_to have_css("[data-page-skeleton-sidebar-aside]")
    expect(rendered_content).not_to include("lg:col-span-8")
  end

  it "renders in the member shell as a rounded panel pair" do
    render_sidebar(shell: :member)
    expect(page).to have_css("[data-page-skeleton-shell='member']")
    expect(page).to have_css(".rounded-2xl")
  end

  it "replaces the form with the success state" do
    render_sidebar(success_message: "Saved", html: "<input id='q'>")
    expect(page).to have_css("[data-page-skeleton-success]")
    expect(page).not_to have_css("input#q")
  end
end
