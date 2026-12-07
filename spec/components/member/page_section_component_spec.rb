# frozen_string_literal: true

require "rails_helper"

RSpec.describe Member::PageSectionComponent, type: :component do
  def render_section(**opts, &block)
    block ||= proc { "x" }
    render_inline(described_class.new(**opts), &block)
  end

  it "wraps content in a site card" do
    render_section { "<p>body</p>".html_safe }
    expect(page).to have_css("section[data-member-card].rounded-xl p", text: "body")
  end

  it "renders an optional title and description above the body" do
    render_section(title: "Refunds", description: "Money back")
    expect(page).to have_css("h2", text: "Refunds")
    expect(page).to have_text("Money back")
  end

  it "renders the title in the public site headline type" do
    render_section(title: "Refunds")
    expect(page.find("h2")[:class]).to include("font-site-heading", "text-site-lg")
  end

  it "supports density: :flush for tables (no inner padding wrapper)" do
    render_section(density: :flush) { "<table></table>".html_safe }
    section = page.find("section[data-member-card]")
    expect(section[:class]).to include("p-0")
    expect(section[:class]).to include("overflow-hidden")
  end

  it "supports density: :compact" do
    render_section(density: :compact)
    expect(page).to have_css("section[data-member-card].p-5")
  end

  it "raises on unknown density" do
    expect { render_section(density: :wat) }.to raise_error(ArgumentError, /density/)
  end

  it "renders a header action beside the title" do
    render_inline(described_class.new(title: "Devices")) do |c|
      c.with_header_action { '<a href="/add">Add</a>'.html_safe }
      "body"
    end

    expect(page).to have_css("header h2", text: "Devices")
    expect(page).to have_css("header a[href='/add']", text: "Add")
  end

  it "renders a footer action bar along the bottom edge" do
    render_inline(described_class.new(title: "Details")) do |c|
      c.with_footer { '<button type="submit">Save</button>'.html_safe }
      "body"
    end

    footer = page.find("[data-member-card-footer]")
    expect(footer).to have_button("Save")
    expect(footer[:class]).to include("border-t", "rounded-b-xl", "-mx-5", "-mb-5")
  end

  it "pads the header itself in a flush card and leaves the footer unbled" do
    render_inline(described_class.new(title: "List", density: :flush)) do |c|
      c.with_footer { "f" }
      "rows"
    end

    expect(page.find("header")[:class]).to include("px-5", "py-4")
    expect(page.find("[data-member-card-footer]")[:class]).not_to include("-mx-5")
  end

  it "omits the footer when none is given" do
    render_section(title: "X")

    expect(page).not_to have_css("[data-member-card-footer]")
  end
end
