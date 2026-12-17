# frozen_string_literal: true

FactoryBot.define do
  factory :support_ticket do
    customer
    user { association :user, :admin, customer: customer }
    sequence(:zammad_ticket_id) { |n| 10_000 + n }
    sequence(:number) { |n| format("%05d", n) }
    sequence(:title) { |n| "Support ticket #{n}" }
    state { "open" }
    last_article_at { Time.current }

    trait :closed do
      state { "closed" }
    end

    trait :pending do
      state { "pending reminder" }
    end

    trait :merged do
      state { "merged" }
    end

    trait :with_agent_reply do
      last_agent_article_at { Time.current }
    end
  end

  factory :support_zammad_settings, class: "Support::ZammadSettings" do
    base_url { "http://zammad.test" }
    callback_base_url { "https://app.example" }
    group_name { "Users" }
    api_token { "test-token" }
    webhook_secret { "webhook-secret" }
  end

  factory :support_zammad_organization, class: "Support::ZammadOrganization" do
    customer
    sequence(:zammad_organization_id) { |n| 100 + n }
  end

  factory :support_zammad_user, class: "Support::ZammadUser" do
    customer
    user { association :user, :admin, customer: customer }
    sequence(:zammad_user_id) { |n| 200 + n }
  end
end
