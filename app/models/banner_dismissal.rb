# frozen_string_literal: true

# Per-viewer acknowledgement of a banner. customer_id is the tenant context
# the viewer dismissed it in (the platform owner acting as several tenants
# acknowledges each tenant separately). A nil expires_at hides the banner
# permanently; a timestamp hides it until then.
class BannerDismissal < ApplicationRecord
  include TenantScoped

  belongs_to :user, class_name: "Authentication::User"

  def self.active_keys(user_id:, customer_id:, now: Time.current)
    return Set.new if user_id.blank? || customer_id.blank?

    where(user_id: user_id, customer_id: customer_id)
      .where("expires_at IS NULL OR expires_at > ?", now)
      .pluck(:banner_key)
      .to_set
  end

  def self.record!(customer_id:, user_id:, key:, expires_at:)
    now = Time.current
    upsert(
      {
        customer_id: customer_id,
        user_id: user_id,
        banner_key: key,
        expires_at: expires_at,
        updated_at: now
      },
      unique_by: :index_banner_dismissals_unique,
      update_only: %i[expires_at updated_at]
    )
    find_by!(customer_id: customer_id, user_id: user_id, banner_key: key)
  end
end
