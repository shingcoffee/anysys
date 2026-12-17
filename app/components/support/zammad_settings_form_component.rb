# frozen_string_literal: true

module Support
  class ZammadSettingsFormComponent < ApplicationComponent
    PARAM_ROOT = :support_zammad_settings
    FIELDS = [
      { name: :base_url, required: true },
      { name: :callback_base_url },
      { name: :group_name },
      { name: :api_token, secret: true }
    ].freeze

    def initialize(settings:, errors:, url:)
      @settings = settings
      @errors = errors.to_h.with_indifferent_access
      @url = url
    end

    attr_reader :settings, :errors, :url

    def field_errors(name)
      Array(errors[name]).map(&:to_s)
    end

    def field_invalid?(name)
      field_errors(name).any?
    end

    # Secrets are write-only: the stored token is never echoed back.
    def field_value(field)
      field[:secret] ? "" : settings.public_send(field[:name])
    end

    def label_classes(field)
      [ "form-label", ("form-label-required" if field[:required]), "mb-0" ].compact.join(" ")
    end

    def cancel_path
      helpers.admin_maintenance_platform_support_desk_path(helpers.params[:customer_id])
    end
  end
end
