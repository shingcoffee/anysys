# frozen_string_literal: true

module CodeGenerators
  class GeneratorValidator
    REQUIRED_METADATA = %i[description category version].freeze

    class << self
      def validate_source(source)
        errors = []
        errors.concat(check_syntax(source))
        return errors if errors.any?

        errors.concat(check_interface(source))
        errors.concat(check_metadata(source))
        errors
      end

      private

      def check_syntax(source)
        RubyVM::InstructionSequence.compile(source)
        []
      rescue SyntaxError => e
        [message(:syntax_error, message: e.message)]
      end

      def check_interface(source)
        errors = []

        unless source.match?(/<\s*(?:::)?(?:CodeGenerators::)?BaseGenerator\b/)
          errors << message(:base_class_required)
        end

        unless source.match?(/def\s+generate_body\b/)
          errors << message(:generate_body_required)
        end

        # config_schema auto-provides validate_config via GeneratorInterface.
        unless source.match?(/def\s+validate_config\b/) || source.match?(/config_schema\s+do\b/)
          errors << message(:config_validation_required)
        end

        errors
      end

      def check_metadata(source)
        errors = []

        unless source.match?(/generator_metadata/)
          errors << message(:metadata_block_required)
          return errors
        end

        REQUIRED_METADATA.each do |field|
          unless source.match?(/^\s+#{field}\s+/)
            errors << message(:metadata_field_required, field: field)
          end
        end

        errors
      end

      def message(key, **variables)
        I18n.t("maint_platform.flash.code_generators.validator.#{key}", **variables)
      end
    end
  end
end
