# frozen_string_literal: true

module PageSkeletons
  module Tokens
    OPTIONS = {
      "accent" => %w[indigo blue emerald rose amber violet teal slate],
      "neutral" => %w[neutral warm cool],
      "corners" => %w[sharp soft round pill],
      "type" => %w[sans geometric grotesk serif display elegant technical mono expressive],
      "backdrop" => %w[plain tint gradient mesh aurora grid dots paper midnight ink],
      "surface" => %w[elevated flat outline glass clay soft brutal paper inset],
      "density" => %w[compact regular spacious],
      "inputs" => %w[outline filled underline],
      "labels" => %w[default bold uppercase],
      "buttons" => %w[filled outline soft gradient]
    }.freeze
    DEFAULTS = {
      "accent" => "indigo",
      "neutral" => "neutral",
      "corners" => "soft",
      "type" => "sans",
      "backdrop" => "plain",
      "surface" => "elevated",
      "density" => "regular",
      "inputs" => "outline",
      "labels" => "default",
      "buttons" => "filled"
    }.freeze
    TOKENS = OPTIONS.keys.freeze

    module_function

    def normalize(hash)
      raw = (hash || {}).to_h.stringify_keys
      tokens = DEFAULTS.merge(raw.slice(*TOKENS))
      OPTIONS.each { |token, allowed| tokens[token] = DEFAULTS[token] unless allowed.include?(tokens[token].to_s) }
      tokens
    end
  end
end
