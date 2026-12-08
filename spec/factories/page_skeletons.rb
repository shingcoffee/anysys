# frozen_string_literal: true

FactoryBot.define do
  factory :page_skeleton do
    sequence(:key) { |n| "style_#{n}" }
    sequence(:name) { |n| "Style #{n}" }
    description { "Best for a distinctive form." }
    source_style { "Custom" }
    category { "general" }
    frame { "auto" }
    tokens { {} }
    position { 0 }
    archived { false }
  end
end
