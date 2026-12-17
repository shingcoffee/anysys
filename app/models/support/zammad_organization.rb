# frozen_string_literal: true

module Support
  # Local mapping from an Anysys customer to its shared Zammad organization.
  class ZammadOrganization < ApplicationRecord
    include TenantScoped

    self.table_name = "support_zammad_organizations"
  end
end
