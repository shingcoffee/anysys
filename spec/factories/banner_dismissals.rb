# frozen_string_literal: true

FactoryBot.define do
  factory :banner_dismissal do
    customer
    user { association :user, :admin, customer: customer }
    sequence(:banner_key) { |n| "example_source-#{n}" }
    expires_at { nil }
  end
end
