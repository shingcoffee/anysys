# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FormFields::TimeFieldComponent, type: :component do
  # Defaults to a labelled "Start Time" field; override any arg.
  def render_time(**opts)
    render_inline(described_class.new(**{ field_name: :start_time, label: 'Start Time' }.merge(opts)))
  end

  it 'renders time input' do
    render_time
    expect(page).to have_css('input[type="time"]')
  end

  it 'renders with value' do
    render_time(value: '14:30')
    expect(page).to have_field('Start Time', with: '14:30')
  end

  it 'renders with min/max constraints' do
    render_time(min: '09:00', max: '17:00')
    expect(page).to have_css('input[min="09:00"]')
    expect(page).to have_css('input[max="17:00"]')
  end

  it 'renders with step attribute' do
    render_time(step: '900')
    expect(page).to have_css('input[step="900"]')
  end

  it 'renders with all three constraints together' do
    render_time(field_name: :meeting_time, label: 'Meeting Time', min: '08:00', max: '18:00', step: '1800')
    expect(page).to have_css('input[type="time"][min="08:00"][max="18:00"][step="1800"]')
  end

  it 'omits min attribute when not provided' do
    render_time
    expect(page).to have_no_css('input[min]')
  end

  it 'omits max attribute when not provided' do
    render_time
    expect(page).to have_no_css('input[max]')
  end

  it 'omits step attribute when not provided' do
    render_time
    expect(page).to have_no_css('input[step]')
  end

  it 'renders as required when required: true' do
    render_time(required: true)
    expect(page).to have_css('input[required]')
  end

  it "renders a leading clock icon" do
    render_time
    expect(page).to have_css("svg.pointer-events-none[aria-hidden='true']")
    expect(page).to have_css("input.pl-10\\!")
  end

  it "renders help_text without leaking it onto the input" do
    render_time(help_text: "Opening hours")
    expect(page).to have_css("p#field_start_time_help", text: "Opening hours")
    expect(page).not_to have_css("input[help_text]")
  end

  describe "private interface" do
    let(:component) { described_class.new(field_name: :start_time, label: 'Start Time', min: '08:00', max: '18:00', step: '900') }

    it "field_type returns :time" do
      expect(component.send(:field_type)).to eq(:time)
    end

    it "input_attributes sets type to time and includes min/max/step" do
      attrs = component.send(:input_attributes)
      expect(attrs[:type]).to eq('time')
      expect(attrs[:min]).to eq('08:00')
      expect(attrs[:max]).to eq('18:00')
      expect(attrs[:step]).to eq('900')
    end

    it "input_attributes omits min/max/step when absent" do
      c = described_class.new(field_name: :start_time, label: 'Start Time')
      attrs = c.send(:input_attributes)
      expect(attrs).not_to have_key(:min)
      expect(attrs).not_to have_key(:max)
      expect(attrs).not_to have_key(:step)
    end
  end
end
