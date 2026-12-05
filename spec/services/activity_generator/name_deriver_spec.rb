# frozen_string_literal: true

require "rails_helper"

RSpec.describe ActivityGenerator::NameDeriver do
  subject(:deriver) { described_class.new }

  # -----------------------------------------------------------------------
  # derive_activity_class_name
  # -----------------------------------------------------------------------
  describe "#derive_activity_class_name" do
    let(:uuid) { "3B8E6F1D-92C4-4A7E-B5D0-6F1C2A9E8D47" }

    it "derives the class from the uuid's hex digits" do
      expect(deriver.derive_activity_class_name(uuid)).to eq("Flowchart3b8e6f1d92c44a7eb5d06f1c2a9e8d47Activity")
    end

    it "derives the same class for the same uuid every time" do
      expect(described_class.new.derive_activity_class_name(uuid)).to eq(deriver.derive_activity_class_name(uuid.downcase))
    end

    it "gives different uuids different classes" do
      expect(deriver.derive_activity_class_name(SecureRandom.uuid)).not_to eq(deriver.derive_activity_class_name(SecureRandom.uuid))
    end

    it "reduces a non-canonical uuid to a digest so only hex digits reach the source" do
      result = deriver.derive_activity_class_name("x\nclass Injected; end")
      expect(result).to eq("Flowchart#{Digest::SHA256.hexdigest("x\nclass Injected; end")[0, 32]}Activity")
    end

    it "names an activity compiled before its record has a uuid" do
      expect(deriver.derive_activity_class_name(nil)).to eq("UnsavedFlowchartActivity")
      expect(deriver.derive_activity_class_name("")).to eq("UnsavedFlowchartActivity")
    end
  end

  # -----------------------------------------------------------------------
  # derive_method_name — normalization
  # -----------------------------------------------------------------------
  describe "#derive_method_name" do
    let(:used_names) { {} }

    def element(label:, type: "process")
      { "label" => label, "type" => type }
    end

    it "converts a label with spaces to snake_case" do
      expect(deriver.derive_method_name(element(label: "Validate User Input"), used_names)).to eq("validate_user_input")
    end

    it "uses element type as fallback when label is blank" do
      expect(deriver.derive_method_name(element(label: "", type: "process"), used_names)).to eq("process")
    end

    it "uses element type as fallback when label is nil" do
      expect(deriver.derive_method_name({ "label" => nil, "type" => "decision" }, used_names)).to eq("decision")
    end

    it "collapses consecutive special chars into a single underscore" do
      expect(deriver.derive_method_name(element(label: "Step!!!Name"), used_names)).to eq("step_name")
    end

    it "strips leading and trailing underscores after normalization" do
      expect(deriver.derive_method_name(element(label: "!!!Step!!!"), used_names)).to eq("step")
    end

    it "uses a per-type counter when the label has no ASCII letters" do
      expect(deriver.derive_method_name(element(label: '!@#$'), used_names)).to eq("process_1")
    end

    it "appends _step for Railway instance methods that are not Ruby keywords" do
      {
        "Initialize" => "initialize_step",
        "Method" => "method_step",
        "Send" => "send_step",
        "Sleep" => "sleep_step",
        "Raise" => "raise_step",
        "Class" => "class_step",
        "Hash" => "hash_step",
        "Freeze" => "freeze_step",
        "Puts" => "puts_step",
        "Instance_variable_get" => "instance_variable_get_step"
      }.each do |label, expected|
        expect(deriver.derive_method_name(element(label: label), {})).to eq(expected)
      end
    end

    it "never returns a name a Railway instance responds to" do
      railway = Trailblazer::Activity::Railway.new
      %w[Initialize Method Send Sleep Raise Class Hash Freeze Puts Instance_variable_get].each do |label|
        name = deriver.derive_method_name(element(label: label), {})
        expect(railway.respond_to?(name, true)).to eq(false), "expected #{name.inspect} not to be a Railway method"
      end
    end

    it "uses type_n for Chinese labels, counting per element type from 1" do
      expect(deriver.derive_method_name(element(label: "创建学生", type: "process"), used_names)).to eq("process_1")
      expect(deriver.derive_method_name(element(label: "创建订单", type: "process"), used_names)).to eq("process_2")
      expect(deriver.derive_method_name(element(label: "创建学生", type: "end"), used_names)).to eq("end_1")
    end

    it "does not suffix ordinary action labels" do
      expect(deriver.derive_method_name(element(label: "Validate"), used_names)).to eq("validate")
      expect(deriver.derive_method_name(element(label: "Save Model"), used_names)).to eq("save_model")
      expect(deriver.derive_method_name(element(label: "Notify"), used_names)).to eq("notify")
    end

    it "keeps mixed ASCII+CJK labels deterministic and collision-safe" do
      expect(deriver.derive_method_name(element(label: "创建学生 Validate"), used_names)).to eq("validate")
      expect(deriver.derive_method_name(element(label: "Validate"), used_names)).to eq("validate_1")
    end

    it "prepends 's_' when the name begins with a digit" do
      expect(deriver.derive_method_name(element(label: "1st Step"), used_names)).to eq("s_1st_step")
    end

    it "appends '_step' when the normalised name is a Ruby reserved word" do
      # 'return' is a reserved word; element label 'Return' normalises to 'return'
      expect(deriver.derive_method_name(element(label: "Return"), used_names)).to eq("return_step")
    end

    it "appends '_step' when label 'end' maps to reserved word" do
      expect(deriver.derive_method_name(element(label: "end"), used_names)).to eq("end_step")
    end

    it "appends '_step' when label 'if' maps to reserved word" do
      expect(deriver.derive_method_name(element(label: "if"), used_names)).to eq("if_step")
    end

    it "appends '_step' when label 'begin' maps to reserved word" do
      expect(deriver.derive_method_name(element(label: "begin"), used_names)).to eq("begin_step")
    end

    it "appends '_step' when label 'class' maps to reserved word" do
      expect(deriver.derive_method_name(element(label: "Class"), used_names)).to eq("class_step")
    end

    it "appends '_step' when label 'module' maps to reserved word" do
      expect(deriver.derive_method_name(element(label: "Module"), used_names)).to eq("module_step")
    end

    it "appends '_step' when label 'nil' maps to reserved word" do
      expect(deriver.derive_method_name(element(label: "nil"), used_names)).to eq("nil_step")
    end

    it "reserves collect_errors" do
      expect(deriver.derive_method_name(element(label: "collect_errors"), used_names)).to eq("collect_errors_step")
    end
  end

  describe "#derive_branch_names" do
    it "follows the A2 naming table" do
      names = deriver.derive_branch_names(
        ["true", "false", "", "high", "value_3", "1", "成功", "success", "high"]
      )
      expect(names.map { |name| [name[:const_name], name[:semantic]] }).to eq([
        ["Yes", :yes],
        ["No", :no],
        ["Otherwise", :otherwise],
        ["High", :high],
        ["Value3", :value_3],
        ["Value1", :value_1],
        ["Branch7", :branch_7],
        ["SuccessBranch", :success_branch],
        ["High2", :high_2]
      ])
    end
  end

  describe "#bind_branches" do
    it "orders outgoing connections by fromPort index, not array order" do
      connections = [
        { "id" => "c_late", "from" => "d1", "to" => "b", "fromPort" => "port_1", "matchValue" => "false" },
        { "id" => "c_first", "from" => "d1", "to" => "a", "fromPort" => "port_0", "matchValue" => "true" }
      ]
      _module_name, branches = deriver.bind_branches(connections, step_name: "route", used_modules: {})
      expect(branches.map { |branch| branch[:match_value] }).to eq(%w[true false])
      expect(branches.map { |branch| branch[:const_name] }).to eq(%w[Yes No])
      expect(branches.map { |branch| branch[:connection_id] }).to eq(%w[c_first c_late])
    end
  end

  describe "#derive_route_module_name" do
    it "camelizes the step name and uniquifies collisions" do
      used = {}
      expect(deriver.derive_route_module_name("is_large_order", used)).to eq("IsLargeOrder")
      expect(deriver.derive_route_module_name("is_large_order", used)).to eq("IsLargeOrder2")
    end

    it "uniquifies foo_1 against foo1 (both camelize to Foo1)" do
      used = {}
      expect(deriver.derive_route_module_name("foo_1", used)).to eq("Foo1")
      expect(deriver.derive_route_module_name("foo1", used)).to eq("Foo12")
    end
  end

  # -----------------------------------------------------------------------
  # derive_method_name — uniqueness / collision handling
  # -----------------------------------------------------------------------
  describe "#derive_method_name uniqueness" do
    it "returns the base name on first use" do
      used = {}
      expect(deriver.derive_method_name({ "label" => "Process Order", "type" => "process" }, used)).to eq("process_order")
    end

    it "returns base_1 on second use of the same base" do
      used = {}
      deriver.derive_method_name({ "label" => "Process Order", "type" => "process" }, used)
      result = deriver.derive_method_name({ "label" => "Process Order", "type" => "process" }, used)
      expect(result).to eq("process_order_1")
    end

    it "returns base_2 on third use" do
      used = {}
      3.times { deriver.derive_method_name({ "label" => "Process Order", "type" => "process" }, used) }
      # third call returns base_2
      expect(used.keys).to include("process_order_2")
    end

    it "skips suffix slots already occupied by a sibling label" do
      # 'Process Order 1' normalises to process_order_1 — if that is registered
      # before the second 'Process Order', the deduper must skip _1 and emit _2.
      used = {}
      # register process_order_1 first (from a sibling label)
      deriver.derive_method_name({ "label" => "Process Order 1", "type" => "process" }, used)
      # first Process Order -> process_order
      deriver.derive_method_name({ "label" => "Process Order", "type" => "process" }, used)
      # second Process Order: _1 is taken, must land on _2
      second_dupe = deriver.derive_method_name({ "label" => "Process Order", "type" => "process" }, used)
      expect(second_dupe).to eq("process_order_2")
    end

    it "tracks used_names correctly across multiple different labels" do
      used = {}
      names = [
        deriver.derive_method_name({ "label" => "Alpha", "type" => "process" }, used),
        deriver.derive_method_name({ "label" => "Beta", "type" => "process" }, used),
        deriver.derive_method_name({ "label" => "Alpha", "type" => "process" }, used)
      ]
      expect(names).to eq(%w[alpha beta alpha_1])
    end
  end
end
