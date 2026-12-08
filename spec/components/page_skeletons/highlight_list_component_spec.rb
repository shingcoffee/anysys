# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::HighlightListComponent, type: :component do
  let(:palette) { PageSkeletons::Palette.for("indigo") }
  let(:highlights) do
    [{ icon: "search", title: "Search", body: "Find records." }]
  end

  it "renders highlight titles, bodies, and decorative icons" do
    render_inline(described_class.new(highlights: highlights, palette: palette))
    expect(page).to have_css("ul[aria-label]")
    expect(page).to have_text("Search")
    expect(page).to have_text("Find records.")
    expect(page).to have_css("svg[aria-hidden='true'][data-icon='search']")
  end

  it "renders nothing when there are no highlights" do
    render_inline(described_class.new(highlights: [], palette: palette))
    expect(page).not_to have_css("ul")
  end

  it "hides bodies in compact mode" do
    render_inline(described_class.new(highlights: highlights, palette: palette, compact: true))
    expect(page).to have_text("Search")
    expect(page).not_to have_text("Find records.")
  end

  it "renders titles as chips without bodies" do
    render_inline(described_class.new(highlights: highlights, palette: palette, variant: :chips, on_brand: true))
    expect(page).to have_text("Search")
    expect(page).not_to have_text("Find records.")
    expect(rendered_content).to include("rounded-full")
  end

  it "renders a 2–4 column strip" do
    render_inline(described_class.new(highlights: highlights, palette: palette, variant: :strip))
    expect(rendered_content).to include("sm:grid-cols-2")
    expect(rendered_content).to include("xl:grid-cols-4")
  end


  it "switches list text and icon tiles to light tones on a dark backdrop" do
    render_inline(described_class.new(highlights: highlights, palette: palette, dark: true))
    expect(page).to have_css("p.text-slate-100", text: "Search")
    expect(page).to have_css("p.text-slate-400", text: "Find records.")
    expect(page).to have_css("span.bg-white\\/10")
    expect(page).not_to have_css(".text-slate-900")
  end

  it "keeps chips unchanged when dark is requested" do
    render_inline(described_class.new(highlights: highlights, palette: palette, variant: :chips, dark: true))
    expect(page).to have_css("li", text: "Search")
    expect(page).not_to have_css(".text-slate-100")
  end
end
