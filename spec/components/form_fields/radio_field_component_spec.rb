# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FormFields::RadioFieldComponent, type: :component do
  let(:options) do
    [
      { 'label' => 'Option A', 'value' => 'a' },
      { 'label' => 'Option B', 'value' => 'b' },
      { 'label' => 'Option C', 'value' => 'c' }
    ]
  end

  def render_radio(**opts)
    render_inline(described_class.new(field_name: :choice, options: options, **opts))
  end

  it 'renders radio buttons for each option' do
    render_radio(label: 'Pick one')
    expect(page).to have_css('input[type="radio"]', count: 3)
  end

  it 'renders labels for each option' do
    render_radio
    expect(page).to have_text('Option A')
    expect(page).to have_text('Option B')
    expect(page).to have_text('Option C')
  end

  it 'renders in inline layout when specified' do
    render_radio(layout: 'inline')
    expect(page).to have_css('.flex.flex-wrap')
  end

  it 'marks selected option' do
    render_radio(value: 'b')
    expect(page).to have_checked_field('Option B')
  end

  it 'keeps a stacked list for five or fewer options' do
    render_radio
    expect(rendered_content).to include("space-y-2")
    expect(rendered_content).not_to include("@md:grid-cols-2")
  end

  it 'uses a two-column container grid when stacked options exceed five' do
    many = (1..6).map { |i| { "label" => "Option #{i}", "value" => i.to_s } }
    render_inline(described_class.new(field_name: :choice, options: many, layout: "vertical"))

    expect(rendered_content).to include("grid gap-2 @md:grid-cols-2")
    expect(rendered_content).not_to include("@2xl:grid-cols-3")
  end

  it 'adds a third container column when stacked options exceed twelve' do
    many = (1..13).map { |i| { "label" => "Option #{i}", "value" => i.to_s } }
    render_inline(described_class.new(field_name: :choice, options: many, layout: "vertical"))

    expect(rendered_content).to include("grid gap-2 @md:grid-cols-2 @2xl:grid-cols-3")
  end

  it 'does not grid an inline layout even with many options' do
    many = (1..13).map { |i| { "label" => "Option #{i}", "value" => i.to_s } }
    render_inline(described_class.new(field_name: :choice, options: many, layout: "inline"))

    expect(rendered_content).to include("flex flex-wrap")
    expect(rendered_content).not_to include("@md:grid-cols-2")
  end

  it 'breaks long option labels' do
    render_radio
    expect(rendered_content).to include("min-w-0 break-words")
  end
end
