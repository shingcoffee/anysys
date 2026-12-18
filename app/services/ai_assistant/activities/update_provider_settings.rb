# frozen_string_literal: true

module AiAssistant
  module Activities
    # Saves the platform-owner settings form for one provider. The vendor
    # section posts api_key and the provider's config fields (funneled into
    # the JSON `config` blob); the jobs section posts transcribe_assignee /
    # generation_assignee, the provider key that should hold each job (blank
    # unassigns it). activate_for! keeps at most one provider per job.
    #
    # A blank api_key keeps the existing encrypted value; a blank non-secret
    # config field clears it back to the provider default. A change to either
    # clears the last Test connection result; saving a generation vendor then
    # refreshes its health and model list in TestConnectionJob.
    class UpdateProviderSettings
      Result = Struct.new(:success?, :model, :errors, keyword_init: true)
      ASSIGNEE_PARAMS = { transcribe: :transcribe_assignee, generation: :generation_assignee }.freeze

      def self.call(...) = new(...).call

      def initialize(provider:, params:)
        @settings = AiAssistant::ProviderSettings.for_provider(provider)
        @params = params.to_h.symbolize_keys
        @assignees = ASSIGNEE_PARAMS.each_with_object({}) do |(job, param), acc|
          acc[job] = @params[param].to_s if @params.key?(param)
        end
      end

      def call
        return save_assignees if @assignees.any? && !vendor_fields_submitted?

        @settings.api_key = @params[:api_key].presence || @settings.api_key if @params.key?(:api_key)
        config = merged_config
        forget_health_check if config != @settings.config_json || @settings.will_save_change_to_api_key?
        @settings.config = config.to_json
        errors = assignee_errors
        contract = AiAssistant::Contracts::ProviderSettings.new(@settings)
        unless errors.empty? && contract.validate({}) && @settings.valid?
          return failure(errors + contract.errors.full_messages + @settings.errors.full_messages, model: with_persisted_secrets)
        end

        AiAssistant::ProviderSettings.transaction do
          @settings.save!
          apply_assignees!
        end
        refresh_models
        Result.new(success?: true, model: @settings.reload, errors: [])
      end

      private

      def save_assignees
        errors = assignee_errors
        return failure(errors) if errors.any?

        AiAssistant::ProviderSettings.transaction { apply_assignees! }
        Result.new(success?: true, model: @settings.reload, errors: [])
      end

      def failure(errors, model: @settings)
        Result.new(success?: false, model: model, errors: errors.uniq)
      end

      def vendor_fields_submitted?
        @params.key?(:api_key) || provider_class.config_fields.any? { |field| @params.key?(field[:name].to_sym) }
      end

      def assignee_errors
        @assignees.filter_map do |job, key|
          next if key.blank?

          assignee = AiAssistant::Providers.for(key)
          next I18n.t("ai_assistant.platform_settings.errors.#{job}_unsupported") unless assignee.public_send(:"supports_#{job}?")

          I18n.t("ai_assistant.platform_settings.errors.unconfigured_assignee") unless assignee_row(key)&.configured?
        rescue ArgumentError
          I18n.t("ai_assistant.platform_settings.errors.unknown_provider")
        end
      end

      # The provider being edited is judged on the credentials just submitted.
      def assignee_row(key)
        key == @settings.provider ? @settings : AiAssistant::ProviderSettings.find_by(provider: key)
      end

      def apply_assignees!
        @assignees.each do |job, key|
          if key.blank?
            AiAssistant::ProviderSettings.find_by(AiAssistant::ProviderSettings.job_column(job) => true)&.deactivate_for!(job)
          else
            AiAssistant::ProviderSettings.for_provider(key).activate_for!(job)
          end
        end
      end

      # The last Test connection ran against other settings, so its result
      # (often an error from before the vendor was set up) no longer applies.
      def forget_health_check
        @settings.assign_attributes(last_health_check_status: nil, last_health_check_message: nil,
                                    last_health_check_at: nil)
      end

      def refresh_models
        return unless provider_class.supports_generation? && @settings.configured?

        AiAssistant::TestConnectionJob.perform_later(@settings.id)
      end

      # A submitted-but-blank config field clears the stored value so the
      # provider default applies again; a field the form did not submit is left
      # untouched. Secrets never travel through here — `api_key` is the only
      # encrypted attribute and #call keeps its existing value when blank.
      def merged_config
        provider_class.config_fields.each_with_object(@settings.config_json.dup) do |field, config|
          next unless @params.key?(field[:name].to_sym)

          value = @params[field[:name].to_sym].to_s
          value.strip.empty? ? config.delete(field[:name].to_s) : config[field[:name].to_s] = value
        end
      end

      # The failed model is re-rendered: keep submitted plain values, but report
      # secrets as stored so an unsaved secret never shows as "saved".
      def with_persisted_secrets
        @settings.restore_attributes(%w[api_key])
        stored = @settings.class.new(config: @settings.attribute_in_database(:config)).config_json
        config = @settings.config_json.dup
        provider_class.config_fields.select { |field| field[:type] == :password }.each do |field|
          name = field[:name].to_s
          stored.key?(name) ? config[name] = stored[name] : config.delete(name)
        end
        @settings.config = config.to_json
        @settings
      end

      def provider_class = @settings.provider_class
    end
  end
end
