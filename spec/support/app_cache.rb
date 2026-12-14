# frozen_string_literal: true

# The test environment uses :null_store, so AppCache recomputes every read.
# Tag an example `:app_cache` to run it against a fresh memory store instead.
RSpec.configure do |config|
  config.around(:each, :app_cache) do |example|
    prior = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    example.run
  ensure
    Rails.cache = prior
  end
end
