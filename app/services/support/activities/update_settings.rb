# frozen_string_literal: true

module Support
  module Activities
    class UpdateSettings < Base
      def initialize(params:)
        @params = slice_params(params, :base_url, :callback_base_url, :group_name, :api_token)
                    .transform_values { |value| value.to_s.strip.presence }
      end

      def call
        contract = Support::Contracts::Settings.new(settings)
        return contract_failure(contract, model: settings) unless contract.validate(@params)

        contract.sync
        settings.api_token = @params[:api_token] if @params[:api_token]
        settings.save!
        Result.ok(settings)
      end
    end
  end
end
