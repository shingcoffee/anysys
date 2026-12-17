# frozen_string_literal: true

module Mailers
  # Shared HTML chrome for platform-sent transactional mail (auth, MFA,
  # billing). Table layout and inline styles are not a Tailwind violation:
  # mail clients strip <style> blocks and never load the app CSS bundle.
  #
  # Same brand chrome as the app: neutral canvas, white card, sans type and
  # the violet Sapphire accent, led by the app icon. Billing notices add a
  # receipt block and a fact table inside the same chrome.
  class ShellComponent < ApplicationComponent
    Fact = Struct.new(:label, :value, :emphasize, keyword_init: true)

    SANS = "Inter,-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,'Helvetica Neue',Arial,sans-serif"

    # Hex copies of the app/assets/tailwind/application.css @theme tokens
    # (mail clients cannot resolve CSS variables). Keep them in step.
    PALETTE = {
      canvas: "#f4f6f8",          # --color-canvas
      surface: "#ffffff",         # --color-surface
      border: "#e8ebf0",          # --color-border-subtle
      rule: "#f1f3f6",
      divider: "#dde1e7",         # --color-border
      text: "#111827",            # --color-text-primary
      text_secondary: "#4b5563",  # --color-text-secondary
      text_tertiary: "#6b7280",   # --color-text-tertiary
      text_muted: "#9ca3af",      # --color-text-muted
      accent: "#7c3aed",          # --color-member-accent
      accent_text: "#6d28d9",     # --color-member-accent-text
      accent_ink: "#4c1d95",      # --color-member-accent-ink
      accent_soft: "#ede9fe",     # --color-member-accent-soft
      accent_subtle: "#f5f3ff",   # --color-member-accent-subtle
      accent_light: "#a78bfa",
      icon_tile: "#2a1260"
    }.freeze

    LOGO_PATH = "/icon.png"

    # @param preheader [String] hidden inbox-preview text
    # @param brand [String] wordmark
    # @param heading [String] small kicker above the headline
    # @param title [String] short headline — never the recipient address
    # @param body [String] supporting paragraph
    # @param footer [String] sender line under the card
    # @param greeting [String, nil] personalized line under the headline
    # @param ignore [String, nil] "if you didn't request this" line
    # @param note [String, nil] extra paragraph after the CTA / facts
    # @param action [String, nil] CTA label
    # @param action_url [String, nil] absolute URL for the button and fallback
    # @param fallback [String, nil] copy above the printed URL
    # @param facts [Array<Hash, Fact>] labeled rows for billing receipts
    # @param highlight [String, nil] large featured value (usually an amount)
    # @param highlight_caption [String, nil] label above the highlight
    def initialize(
      preheader:, brand:, heading:, title:, body:, footer:,
      greeting: nil, ignore: nil, note: nil,
      action: nil, action_url: nil, fallback: nil,
      facts: [], highlight: nil, highlight_caption: nil
    )
      @preheader = preheader
      @brand = brand
      @heading = heading
      @title = title
      @body = body
      @footer = footer
      @greeting = greeting
      @ignore = ignore
      @note = note
      @action = action
      @action_url = action_url
      @fallback = fallback
      @highlight = highlight
      @highlight_caption = highlight_caption
      @facts = Array(facts).map { |fact| coerce_fact(fact) }
    end

    attr_reader :preheader, :brand, :heading, :title, :body, :footer,
                :greeting, :ignore, :note, :action, :action_url, :fallback,
                :facts, :highlight, :highlight_caption

    def action?
      action.present? && action_url.present?
    end

    def facts?
      facts.any?
    end

    def highlight?
      highlight.present?
    end

    def greeting?
      greeting.present?
    end

    def display_value(value)
      value.presence || I18n.t("mailers.shell.blank_value")
    end

    def fact_rule?(index)
      index < facts.length - 1
    end

    def sans
      SANS.html_safe
    end

    def color(name)
      PALETTE.fetch(name)
    end

    # Absolute because mail has no request; built from the canonical origin
    # so links and the letterhead share one host.
    def logo_url
      ActionDispatch::Http::URL.full_url_for(
        path: LOGO_PATH,
        **Rails.application.default_url_options.slice(:host, :protocol, :port)
      )
    end

    private

    def coerce_fact(fact)
      return fact if fact.is_a?(Fact)

      data = fact.to_h.symbolize_keys
      Fact.new(
        label: data[:label],
        value: data[:value],
        emphasize: data.fetch(:emphasize, false)
      )
    end
  end
end
