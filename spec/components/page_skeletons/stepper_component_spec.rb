# frozen_string_literal: true

require "rails_helper"
require_relative "standins"

RSpec.describe PageSkeletons::StepperComponent, type: :component do
  include PageSkeletonsComponentHelpers

  def render_stepper(**opts)
    shell = opts.delete(:shell) || :public
    html = opts.delete(:html) || "<p class='form-body'>FORM</p>"
    success = opts.delete(:success_message)
    journey = opts.delete(:journey)
    journey_step = opts.delete(:journey_step)
    render_frame(
      layout: build_layout(key: "stepper", journey_rail: opts.delete(:journey_rail) { journey.present? }, **opts),
      shell: shell,
      success_message: success,
      journey: journey,
      journey_step: journey_step,
      html: html
    )
  end

  it "renders title, eyebrow, subtitle, highlights, intro, and note when present" do
    render_stepper(intro: [{ "type" => "heading", "text" => "Account details" }])
    expect(page).to have_css("h1", text: "Your account")
    expect(page).to have_text("Join us")
    expect(page).to have_text("A few details.")
    expect(page).to have_text("Find records")
    expect(page).to have_text("Account details")
    expect(page).to have_text("We never share your email.")
    expect(page).to have_css(".form-body", text: "FORM")
  end

  it "hides optional chrome when blank" do
    render_stepper(eyebrow: nil, subtitle: nil, highlights: [], intro: [], note: nil)
    expect(page).to have_css("h1", text: "Your account")
    expect(page).not_to have_text("Join us")
    expect(page).not_to have_text("Find records")
    expect(page).not_to have_text("We never share your email.")
  end

  it "applies form_width classes" do
    render_stepper(form_width: :narrow)
    expect(page).to have_css(".max-w-md")
    render_stepper(form_width: :wide)
    expect(page).to have_css(".max-w-3xl")
  end

  it "hides the rail when no journey is present" do
    render_stepper(journey_rail: true, journey: nil)
    expect(page).not_to have_css("[data-page-skeleton-step-rail]")
  end

  it "renders rail states for a real journey" do
    customer = create(:customer)
    admin = create(:user, :admin, customer: customer)
    Current.customer = customer
    Current.user = admin
    steps = [
      { "key" => "start", "kind" => "create", "action_key" => "student_new", "label" => "Account" },
      { "key" => "relate_1", "kind" => "relate", "action_key" => "student_add_course", "label" => "Branch", "inputs" => { "student" => "start" } },
      { "key" => "finish", "kind" => "finish", "target" => { "kind" => "record", "step" => "start" } }
    ]
    journey = create(:journey, customer: customer, definition: { "steps" => steps }.to_json)

    render_stepper(journey: journey, journey_step: "start", journey_rail: true)

    rail = page.find("[data-page-skeleton-step-rail]")
    expect(rail).to have_css("li[data-state='current']", text: "Account")
    expect(rail).to have_css("li[data-state='upcoming']", text: "Branch")
    expect(rail).to have_text("Current")
    expect(rail).to have_css(".lg\\:sticky")
  ensure
    Current.reset
  end

  it "replaces the form with the success state" do
    render_stepper(success_message: "Done", html: "<input id='s'>")
    expect(page).to have_css("[data-page-skeleton-success]")
    expect(page).not_to have_css("input#s")
  end
end
