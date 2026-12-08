# frozen_string_literal: true

module PageSkeletons
  # Realistic sample fields so an owner can preview tokens on real inputs.
  # +compact+ keeps the first few fields for catalog thumbnails.
  class PreviewSampleComponent < ApplicationComponent
    def initialize(theme: {}, compact: false)
      @theme = theme.is_a?(Hash) ? theme.stringify_keys : {}
      @compact = compact
    end

    attr_reader :theme

    def compact?
      @compact
    end

    def field(name)
      t("platform_page_skeletons.preview.sample.fields.#{name}")
    end

    def select_options
      [
        [t("platform_page_skeletons.preview.sample.options.member"), "member"],
        [t("platform_page_skeletons.preview.sample.options.admin"), "admin"],
        [t("platform_page_skeletons.preview.sample.options.owner"), "owner"]
      ]
    end

    def radio_options
      [
        { "label" => t("platform_page_skeletons.preview.sample.options.starter"), "value" => "starter" },
        { "label" => t("platform_page_skeletons.preview.sample.options.growth"), "value" => "growth" },
        { "label" => t("platform_page_skeletons.preview.sample.options.scale"), "value" => "scale" }
      ]
    end
  end
end
