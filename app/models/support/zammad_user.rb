# frozen_string_literal: true

module Support
  # Local mapping from an Anysys admin to their Zammad customer-role user.
  class ZammadUser < ApplicationRecord
    include TenantScoped

    self.table_name = "support_zammad_users"

    belongs_to :user, class_name: "Authentication::User"

    def self.zammad_id_for(user)
      find_by(user_id: user.id)&.zammad_user_id
    end
  end
end
