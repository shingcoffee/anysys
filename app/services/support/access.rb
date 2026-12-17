# frozen_string_literal: true

module Support
  # Single answer to "who may use the tenant help desk". Platform owners answer
  # tickets in Zammad, so they never open one from the app; members have no
  # admin surface to file from.
  module Access
    module_function

    def requester?(user, customer_id)
      user.present? && user.admin? && !user.platform_owner? && customer_id.present?
    end

    # Read-only lookup: rendering chrome must not create the settings row.
    def can_open_ticket?(user, customer_id)
      requester?(user, customer_id) && Support::ZammadSettings.first&.configured? == true
    end
  end
end
