# frozen_string_literal: true

require "rails_helper"

RSpec.describe FormFields::TextFieldComponent, type: :component do
  it "renders a password input without reflecting a supplied secret" do
    render_inline(described_class.new(field_name: "entity[password]", label: "Password", input_type: "password", value: "do-not-reflect"))
    expect(page).to have_css('input[type="password"][name="entity[password]"]')
    expect(rendered_content).not_to include("do-not-reflect")
  end

  it "renders a hidden input without a visible label or wrapper" do
    render_inline(described_class.new(field_name: "entity[reference]", label: "Internal reference", input_type: "hidden", value: "42"))
    expect(page).to have_css('input[type="hidden"][name="entity[reference]"][value="42"]', visible: :all)
    expect(page).not_to have_css("label", visible: :all)
    expect(page).not_to have_css("div", visible: :all)
  end

  it "falls back to text for unsupported types" do
    render_inline(described_class.new(field_name: "name", input_type: 'text" onfocus="alert(1)'))
    expect(page).to have_css('input[type="text"]')
    expect(page).not_to have_css("[onfocus]")
  end

  it "keeps a plain text input icon-less" do
    render_inline(described_class.new(field_name: "name", input_type: "text"))
    expect(page).not_to have_css("svg.pointer-events-none")
    expect(page).not_to have_css("input.pl-10\\!")
  end

  it "renders a leading icon for tel, url, search, and password" do
    {
      "tel" => "M2.25 6.75c0 8.284",
      "url" => "M13.19 8.688",
      "search" => "m21 21-5.197-5.197",
      "password" => "M16.5 10.5V6.75"
    }.each do |type, path_prefix|
      render_inline(described_class.new(field_name: type, input_type: type))
      expect(page).to have_css("svg.pointer-events-none[aria-hidden='true'] path[d^='#{path_prefix}']")
      expect(page).to have_css("input.pl-10\\!")
    end
  end
end
