# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::FrameComponent, type: :component do
  include PageSkeletonsComponentHelpers

  it "dispatches every registered skeleton" do
    %w[spotlight stepper classic editorial document minimal cover hero sidebar sections canvas].each do |key|
      render_frame(layout: build_layout(key: key, journey_rail: false))
      expect(page).to have_css("[data-page-skeleton='#{key}']")
    end
  end

  it "lets cover and spotlight go full-bleed without overflow-x-clip" do
    render_frame(layout: build_layout(key: "cover"))
    expect(page).to have_css("[data-page-skeleton-frame='public']")
    expect(page).not_to have_css("[data-page-skeleton-frame='public'].overflow-x-clip")

    render_frame(layout: build_layout(key: "spotlight"))
    expect(page).not_to have_css("[data-page-skeleton-frame='public'].overflow-x-clip")
  end

  it "falls back to classic for an unknown layout key" do
    render_frame(layout: build_layout(key: "mystery"))
    expect(page).to have_css("[data-page-skeleton='classic']")
  end

  it "wraps public shells in a full-viewport main landmark with brand and locale switcher" do
    render_frame(layout: build_layout(key: "classic"), shell: :public, brand_name: "Harbor")
    expect(page).to have_css("[data-page-skeleton-frame='public']")
    expect(page).to have_css("main")
    expect(page).to have_text("Harbor")
    expect(page).to have_css("[data-controller='user-menu']")
  end

  it "omits the extra main, brand mark, and locale switcher in the member shell" do
    render_frame(layout: build_layout(key: "classic"), shell: :member, brand_name: "Harbor")
    expect(page).to have_css("[data-page-skeleton-frame='member']")
    expect(page).not_to have_css("[data-page-skeleton-frame='member'] main")
    expect(page).not_to have_css("[data-controller='user-menu']")
    expect(page).not_to have_css("[data-page-skeleton-frame='member'] > div > div.flex.items-center.gap-3")
  end

  it "renders flash banners in the public shell and not as a second main" do
    render_frame(layout: build_layout(key: "classic"), notice: "Saved.", alert: "Try again.")
    expect(page).to have_css("[data-page-skeleton-flash] [role='status']", text: "Saved.")
    expect(page).to have_css("[data-page-skeleton-flash] [role='alert']", text: "Try again.")
    expect(page).to have_css("main", count: 1)
  end

  it "does not render flash banners in the member shell" do
    render_frame(layout: build_layout(key: "classic"), shell: :member, notice: "Saved.", alert: "Try again.")
    expect(page).not_to have_css("[data-page-skeleton-flash]")
  end

  it "places the rendered form HTML in the main region untouched" do
    render_frame(layout: build_layout(key: "classic"), html: "<input id='keep-me' type='text'>")
    expect(page).to have_css("input#keep-me[type='text']")
  end

  it "replaces the form with the success state when a success message is present" do
    render_frame(
      layout: build_layout(key: "classic"),
      success_message: "Thanks — we saved your response.",
      restart_url: "/again",
      html: "<input id='form-field'>"
    )
    expect(page).to have_css("[data-page-skeleton-success]")
    expect(page).to have_text("You're all set")
    expect(page).to have_text("Thanks — we saved your response.")
    expect(page).to have_link("Submit another response", href: "/again")
    expect(page).not_to have_css("input#form-field")
  end

  it "applies the palette for each known hue and falls back for an unknown hue" do
    %w[indigo blue emerald rose amber violet teal slate].each do |hue|
      render_frame(layout: build_layout(key: "classic"), page: page_double(primary_color: hue))
      expect(page).to have_css("[data-page-skeleton-hue='#{hue}']")
    end

    render_frame(layout: build_layout(key: "classic"), page: page_double(primary_color: "hotpink"))
    expect(page).to have_css("[data-page-skeleton-hue='indigo']")
  end

  it "applies the theme font family" do
    render_frame(layout: build_layout(key: "classic"), page: page_double(font_family: "serif"))
    expect(page).to have_css(".font-serif")
  end

  it "keeps a dense 4-column form inside a narrow frame" do
    html = <<~HTML
      <div class="grid grid-cols-1 gap-6 [&>*]:min-w-0 @md:grid-cols-2 @3xl:grid-cols-4">
        <input class="w-full" /><input class="w-full" /><input class="w-full" /><input class="w-full" />
      </div>
    HTML
    %w[classic minimal cover document].each do |key|
      render_frame(layout: build_layout(key: key, form_width: :narrow), html: html)
      expect(page).to have_css("[data-page-skeleton='#{key}'] [class*='@container']")
    end
  end

  it "breaks a long unbroken title" do
    title = "SupercalifragilisticexpialidociousSupercalifragilisticexpialidocious"
    render_frame(layout: build_layout(key: "classic", title: title, highlights: []))
    expect(page).to have_css("h1.min-w-0.break-words", text: title)
  end

  it "renders four highlights and omits the list when there are none" do
    highlights = 4.times.map { |i| build_highlight(title: "Point #{i + 1}", body: "Body #{i + 1}") }
    render_frame(layout: build_layout(key: "classic", highlights: highlights))
    4.times { |i| expect(page).to have_text("Point #{i + 1}") }

    render_frame(layout: build_layout(key: "classic", highlights: []))
    expect(page).not_to have_css("[aria-label='#{I18n.t("comp_page_skeletons.aria.highlights")}']")
  end

  it "applies dark-backdrop chrome and a light form card" do
    style = build_style(key: "midnight_ink", backdrop: "midnight", surface: "glass", accent: "indigo")
    render_frame(layout: build_layout(key: "classic", style: style, theme: style.theme))
    expect(page).to have_css("[data-page-skeleton-style='midnight_ink']")
    expect(page).to have_css("[data-page-skeleton-frame='public'].bg-slate-950")
    expect(page).to have_css(".text-slate-100")
    expect(rendered_content).to include("bg-white/90")
  end

  it "applies hue, root style, and a font stylesheet from the Style" do
    style = build_style(key: "typed_serif", accent: "rose", type: "serif")
    render_frame(layout: build_layout(key: "classic", style: style, theme: style.theme))
    expect(page).to have_css("[data-page-skeleton-hue='rose']")
    expect(page).to have_css("[data-page-skeleton-style='typed_serif']")
    expect(rendered_content).to include("--font-")
    expect(page).to have_css("link[rel='stylesheet'][href]")
  end

  it "applies each surface token to the form card" do
    PageSkeletons::Tokens::OPTIONS.fetch("surface").each do |surface|
      style = build_style(key: "surface_#{surface}", surface: surface)
      render_frame(layout: build_layout(key: "classic", style: style, theme: style.theme))
      expect(page).to have_css("[data-page-skeleton-style='surface_#{surface}']")
      expect(rendered_content).to include(PageSkeletons::Skin.for(style).classic_card_classes)
    end
  end
end
