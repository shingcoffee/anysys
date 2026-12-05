# frozen_string_literal: true

require "rails_helper"

RSpec.describe ActivityGenerator, "flowcharts sharing a name" do
  let(:customer) { create(:customer) }

  def child_config(marker)
    {
      "elements" => [
        { "id" => "start", "type" => "start", "label" => "Start", "properties" => {} },
        { "id" => "assign", "type" => "process", "label" => "Assign", "properties" => { "steps" => [
          { "action" => "assign_value", "config" => { "resultVar" => marker, "valueType" => "string", "stringValue" => "ran" } }
        ] } },
        { "id" => "end", "type" => "end", "label" => "End", "properties" => {} }
      ],
      "connections" => [
        { "id" => "c1", "from" => "start", "to" => "assign" },
        { "id" => "c2", "from" => "assign", "to" => "end" }
      ],
      "metadata" => {}
    }.to_json
  end

  def parent_config(*child_ids)
    subflows = child_ids.each_with_index.map do |id, index|
      { "id" => "sf#{index}", "type" => "subflow", "label" => "Call #{index}", "properties" => { "flowchartId" => id } }
    end
    chain = ["s", *subflows.map { |element| element["id"] }, "e"]
    {
      "elements" => [
        { "id" => "s", "type" => "start", "label" => "Start", "properties" => {} },
        *subflows,
        { "id" => "e", "type" => "end", "label" => "End", "properties" => {} }
      ],
      "connections" => chain.each_cons(2).map { |from, to| { "id" => "#{from}-#{to}", "from" => from, "to" => to } },
      "metadata" => {}
    }.to_json
  end

  def child(marker, **attributes)
    create(:flowchart, :launched_status, customer: customer, name: "Enrol Student",
      configuration: child_config(marker), **attributes)
  end

  def run(parent)
    Current.set(customer: customer, user: find_or_create_platform_owner) { ActivityTracer.new(parent).call({}) }
  end

  def class_name(flowchart) = described_class.activity_class_name(flowchart)

  it "compiles and runs a subflow named like its parent under distinct classes" do
    callee = child("child_marker")
    parent = create(:flowchart, customer: customer, name: "Enrol Student", configuration: parent_config(callee.id))

    expect(class_name(parent)).not_to eq(class_name(callee))
    expect(parent.activity).to include("class #{class_name(parent)} < Trailblazer::Activity::Railway")
    expect(parent.activity).to include("step Subprocess(#{class_name(callee)})")
    result = run(parent)
    expect(result.error).to be_nil
    expect(result.ctx[:child_marker]).to eq("ran")
  end

  it "runs two same-named sibling subflows of one customer as separate classes" do
    first = child("first_marker")
    second = child("second_marker")
    parent = create(:flowchart, customer: customer, name: "Parent", configuration: parent_config(first.id, second.id))

    expect(class_name(first)).not_to eq(class_name(second))
    expect(parent.activity).to include("Subprocess(#{class_name(first)})", "Subprocess(#{class_name(second)})")
    result = run(parent)
    expect(result.error).to be_nil
    expect(result.ctx).to include(first_marker: "ran", second_marker: "ran")
  end

  it "runs a shared subflow beside a customer subflow of the same name" do
    shared = create(:flowchart, :shared_type, :launched_status, name: "Enrol Student", configuration: child_config("shared_marker"))
    own = child("own_marker")
    parent = create(:flowchart, customer: customer, name: "Enrol Student", configuration: parent_config(shared.id, own.id))

    expect([parent, shared, own].map { |flowchart| class_name(flowchart) }.uniq.size).to eq(3)
    result = run(parent)
    expect(result.error).to be_nil
    expect(result.ctx).to include(shared_marker: "ran", own_marker: "ran")
  end

  it "launches a parent named like its subflow" do
    callee = child("child_marker")
    parent = create(:flowchart, customer: customer, name: "Enrol Student", configuration: parent_config(callee.id))

    expect { parent.launch! }.not_to raise_error
    expect(parent.reload).to be_launched
    expect(run(parent).ctx[:child_marker]).to eq("ran")
  end

  it "keeps a compiled parent calling a launched subflow after the subflow is renamed" do
    callee = child("child_marker")
    parent = create(:flowchart, :launched_status, customer: customer, name: "Parent", configuration: parent_config(callee.id))
    compiled = parent.activity

    callee.update!(name: "Renamed Student")

    expect(parent.reload.activity).to eq(compiled)
    expect(compiled).to include("Subprocess(#{class_name(callee.reload)})")
    expect(run(parent).ctx[:child_marker]).to eq("ran")
  end
end
