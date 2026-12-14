# frozen_string_literal: true

# Read-through Rails.cache layer for data that most requests read but that
# changes rarely. Cache plain data only (hashes, strings, booleans), never
# Active Record objects, and nothing per-user, time-windowed or used for
# authorization.
#
# Every entry lives under exactly one prefix, so one customer's entries can
# never answer another customer's read:
#
#   AppCache.platform.fetch("page_skeleton_styles") { ... }  # app_cache/v1/platform/...
#   AppCache.customer(customer_id).expire("feature_modules")  # app_cache/v1/customer/<id>/...
#
# Writers expire their keys through AppCacheExpiry. TTL only bounds how long a
# missed expiry (a bulk SQL write, or a fill racing a commit) can serve stale
# data.
module AppCache
  NAMESPACE = "app_cache/v1"
  TTL = 5.minutes

  Scope = Data.define(:prefix) do
    def fetch(*key, &) = Rails.cache.fetch([*prefix, *key], expires_in: TTL, &)

    def expire(*key) = Rails.cache.delete([*prefix, *key])
  end

  def self.platform = Scope.new(prefix: [NAMESPACE, "platform"])

  # A blank or malformed id raises instead of falling back to a shared entry.
  def self.customer(customer_id)
    id = customer_id.to_s
    raise ArgumentError, "AppCache.customer needs a customer id, got #{customer_id.inspect}" unless id.match?(/\A[1-9]\d*\z/)

    Scope.new(prefix: [NAMESPACE, "customer", id])
  end
end
