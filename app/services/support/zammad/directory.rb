# frozen_string_literal: true

module Support
  module Zammad
    # Find-or-create the customer's shared Zammad organization and each admin's
    # Zammad customer-role user. Every admin call acts `From` the returned user,
    # so that user must be exactly a Customer in this customer's organization:
    # a found user is checked before reuse, and a stored mapping is re-checked
    # (Zammad admins can change roles and organizations at any time). Anything
    # else raises IdentityConflict.
    class Directory
      CUSTOMER_ROLE = "Customer"
      VERIFIED_TTL = 5.minutes
      ROLE_CATALOG_TTL = 1.hour

      class << self
        def organization_id_for(customer)
          stored = Support::ZammadOrganization.find_by(customer_id: customer.id)
          return stored.zammad_organization_id if stored

          remote = Connection.open do |client|
            client.organization.create({ name: "#{customer.name} (#{customer.id})", shared: true })
          end
          Support::ZammadOrganization.create_or_find_by!(customer_id: customer.id) do |row|
            row.zammad_organization_id = remote.id
          end.zammad_organization_id
        end

        def user_id_for(user)
          org_id = organization_id_for(user.customer)
          stored = Support::ZammadUser.find_by(user_id: user.id)
          return verify_stored!(stored.zammad_user_id, org_id) if stored

          remote = Connection.open do |client|
            reusable_user(client, user, org_id) || create_user(client, user, org_id)
          end
          Support::ZammadUser.create_or_find_by!(user_id: user.id) do |row|
            row.customer_id = user.customer_id
            row.zammad_user_id = remote.id
          end.zammad_user_id
        end

        private

        def reusable_user(client, user, org_id)
          existing = client.user.search({ query: "email:#{user.email}" }).find do |row|
            row.email.to_s.casecmp?(user.email.to_s)
          end
          return unless existing
          raise IdentityConflict unless reusable_customer?(existing, org_id, client)

          ensure_in_organization!(existing, org_id)
          existing
        end

        def create_user(client, user, org_id)
          client.user.create({
            firstname: user.first_name,
            lastname: user.last_name,
            email: user.email,
            organization_id: org_id,
            roles: [ CUSTOMER_ROLE ]
          })
        end

        def verify_stored!(zammad_user_id, org_id)
          cache_key = [ "support/zammad/verified_user", zammad_user_id, org_id ]
          return zammad_user_id if Rails.cache.read(cache_key)

          Connection.open do |client|
            remote = client.user.find(zammad_user_id)
            raise IdentityConflict unless reusable_customer?(remote, org_id, client)
          end
          Rails.cache.write(cache_key, true, expires_in: VERIFIED_TTL)
          zammad_user_id
        end

        def reusable_customer?(zammad_user, org_id, client)
          customer_roles_only?(zammad_user, client) && organization_ok?(zammad_user, org_id)
        end

        # `role_ids` is authoritative; the expanded `roles` names may be partial.
        def customer_roles_only?(zammad_user, client)
          ids = Array(zammad_user.role_ids).map(&:to_i).uniq
          ids.any? && ids.map { |id| role_catalog(client)[id] } == [ CUSTOMER_ROLE ]
        end

        def role_catalog(client)
          Rails.cache.fetch("support/zammad/role_catalog", expires_in: ROLE_CATALOG_TTL) do
            client.role.all.to_h { |role| [ role.id.to_i, role.name.to_s ] }
          end
        end

        # No organization yet, or this customer's organization and nothing else.
        def organization_ok?(zammad_user, org_id)
          wanted = org_id.to_i
          primary = zammad_user.organization_id.presence&.to_i
          others = Array(zammad_user.organization_ids).map(&:to_i).uniq
          [ nil, wanted ].include?(primary) && [ [], [ wanted ] ].include?(others)
        end

        def ensure_in_organization!(zammad_user, org_id)
          in_org = Array(zammad_user.organization_ids).map(&:to_i).include?(org_id.to_i)
          return if in_org && zammad_user.organization_id.present?

          zammad_user.organization_ids = [ org_id ]
          zammad_user.organization_id = org_id if zammad_user.organization_id.blank?
          zammad_user.save
        end
      end
    end
  end
end
