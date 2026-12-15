# frozen_string_literal: true

module FlowchartDefinitions
  # JSON Schema of the flowchart fill the assistant LLM emits, plus a
  # prompt fragment (rules, CRUD templates, few-shots). Step-action enum
  # and palette are derived from ActionCatalog. The chat pass and a
  # sub-system build's form processing share the modelling rules; each
  # brings its own reply contract and examples.
  class StructureSchema
    SCHEMA_PATH = Pathname.new(__FILE__).sub_ext(".json")
    PROMPT_PATH = Pathname.new(__FILE__).sub_ext(".prompt.txt")
    PROCESSING_PROMPT_PATH = Pathname.new(__FILE__).sub_ext(".processing.prompt.txt")
    RULES_PATH = Pathname.new(__FILE__).sub_ext(".rules.txt")

    def self.json
      @json ||= begin
        schema = JSON.parse(SCHEMA_PATH.read)
        action = schema.dig("$defs", "step", "properties", "action")
        if action.is_a?(Hash)
          action["enum"] = Palette.canonical_keys
          action["description"] = "Canonical ActionCatalog step-action key from the palette. Do not invent names."
        end
        schema
      end
    end

    def self.prompt = render(PROMPT_PATH)

    def self.processing_prompt = render(PROCESSING_PROMPT_PATH)

    def self.prompt_examples(path = PROMPT_PATH)
      path.read.scan(/^Output:\n(\{.*\})$/).flatten.map { |raw| JSON.parse(raw) }
    end

    def self.render(path)
      format(path.read, rules: RULES_PATH.read.strip, schema: JSON.pretty_generate(json), palette: Palette.prompt)
    end
    private_class_method :render

    def self.reset!
      @json = nil
    end
  end
end
