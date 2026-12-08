# frozen_string_literal: true

module PageSkeletons
  module Admin
    # Backdrop (light / dark) and accent swatch dots for catalog cards.
    class SwatchesComponent < ApplicationComponent
      def initialize(style:)
        @skin = PageSkeletons::Skin.for(style)
        @tokens = style.tokens
      end

      attr_reader :skin

      def backdrop_class
        skin.dark? ? "bg-neutral-900 ring-1 ring-neutral-700" : "bg-white ring-1 ring-border"
      end

      def accent_class
        skin.accent_bar
      end

      def backdrop_label
        I18n.t("page_skeletons.tokens.backdrop.values.#{@tokens["backdrop"]}")
      end

      def accent_label
        I18n.t("page_skeletons.tokens.accent.values.#{@tokens["accent"]}")
      end
    end
  end
end
