# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::PageLayoutComponent, type: :component do
  # Renders the layout with a default "primary" slot; yields the component so
  # examples can attach hero/aside slots. Pass primary: to override the body text.
  def render_layout(primary: "primary")
    render_inline(described_class.new) do |c|
      c.with_primary { primary }
      yield c if block_given?
    end
  end

  it "renders the primary slot inside the layout wrapper" do
    render_layout(primary: "primary content")

    expect(page).to have_text("primary content")
    expect(page).to have_css("[data-component='member-page-layout']")
  end

  it "omits any hero markup when the hero slot is not provided" do
    render_layout

    expect(page).not_to have_text("hero")
    expect(page).not_to have_css("[data-test='hero-content']")
  end

  it "lets primary span the full column when no aside is given" do
    render_layout

    expect(page).to have_text("primary")
    expect(page).not_to have_css(".grid")
    expect(page).not_to have_css("aside")
  end

  it "renders the hero slot before the primary content when given" do
    render_layout do |c|
      c.with_hero { '<div data-test="hero-content">hero</div>'.html_safe }
    end

    hero_index    = page.native.to_s.index("hero-content")
    primary_index = page.native.to_s.index("primary")
    expect(hero_index).to be < primary_index
  end

  it "splits primary and aside 8/4 from xl up when an aside is given" do
    render_layout do |c|
      c.with_aside { "aside content" }
    end

    expect(page).to have_css(".grid.grid-cols-1.xl\\:grid-cols-12")
    expect(page).to have_css(".xl\\:col-span-8", text: "primary")
    expect(page).to have_css("aside.xl\\:col-span-4", text: "aside content")
  end

  it "renders the header slot above the hero and the columns, outside the aside grid" do
    render_layout do |c|
      c.with_header { '<header data-test="page-header">Title</header>'.html_safe }
      c.with_hero { '<div data-test="hero-content">hero</div>'.html_safe }
      c.with_aside { "aside content" }
    end

    html = page.native.to_s
    expect(html.index("page-header")).to be < html.index("hero-content")
    expect(page).not_to have_css(".grid [data-test='page-header']")
  end
end
