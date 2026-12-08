# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::StepRailComponent, type: :component do
  let(:customer) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:steps) do
    [
      { "key" => "start", "kind" => "create", "action_key" => "student_new", "label" => "Account" },
      { "key" => "relate_1", "kind" => "relate", "action_key" => "student_add_course", "label" => "Branch", "inputs" => { "student" => "start" } },
      { "key" => "finish", "kind" => "finish", "target" => { "kind" => "record", "step" => "start" } }
    ]
  end
  let(:journey) { create(:journey, customer: customer, definition: { "steps" => steps }.to_json) }
  let(:palette) { PageSkeletons::Palette.for("emerald") }

  before do
    Current.customer = customer
    Current.user = admin
  end

  after { Current.reset }

  it "marks done, current, and upcoming steps using ProgressComponent state logic" do
    render_inline(described_class.new(journey: journey, journey_step: "relate_1", palette: palette))

    rail = page.find("[data-page-skeleton-step-rail]")
    expect(rail).to have_css("li[data-state='done']", text: "Account")
    expect(rail).to have_css("li[aria-current='step'][data-state='current']", text: "Branch")
    expect(rail).to have_text("Current")
    expect(rail).to have_css(".lg\\:sticky")
    expect(rail["aria-label"]).to eq(I18n.t("journeys.runtime.step_of", current: 2, total: 2))
  end
end
