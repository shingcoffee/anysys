# frozen_string_literal: true

require "prism"

module CodeGenerators
  # Summarises the ctx keys a generated step body reads and writes. Literal
  # `ctx[:key]` access comes from IoExtractor::BodyAnalyzer so the detail page,
  # test runs and IO endpoints agree; `ctx.dig(:key, ...)` / `ctx.fetch(:key)`
  # reads are added from the AST because BodyAnalyzer reports brackets only.
  class CodeIntrospector
    METHOD_READS = %i[dig fetch].freeze

    class << self
      def analyze(code_string)
        source = code_string.to_s
        return { inputs: [], outputs: [] } if source.strip.empty?

        ast = IoExtractor::BodyAnalyzer.call(source)
        {
          inputs: public_pins(ast[:reads].map { |read| read[:pin] } + method_reads(source)),
          outputs: public_pins(ast[:writes].map { |write| write[:pin] })
        }
      end

      private

      def public_pins(pins)
        pins.reject { |pin| pin.start_with?("_") }.uniq.sort
      end

      def method_reads(source)
        parsed = Prism.parse(source)
        return [] unless parsed.success?

        pins = []
        queue = [parsed.value]
        while (node = queue.pop)
          queue.concat(node.compact_child_nodes)
          next unless node.is_a?(Prism::CallNode) && METHOD_READS.include?(node.name) && ctx_receiver?(node.receiver)

          key = node.arguments&.arguments&.first
          pins << key.unescaped if key.is_a?(Prism::SymbolNode)
        end
        pins
      end

      def ctx_receiver?(receiver)
        receiver.is_a?(Prism::CallNode) && receiver.name == :ctx && receiver.receiver.nil? && receiver.arguments.nil?
      end
    end
  end
end
