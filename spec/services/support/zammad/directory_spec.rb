# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Zammad::Directory do
  let(:customer) { create(:customer, name: "Acme") }
  let(:admin) { create(:user, :admin, customer: customer, email: "ada@example.com", first_name: "Ada", last_name: "Admin") }

  before { configure_zammad! }

  describe ".organization_id_for" do
    it "reuses a stored organization id without calling Zammad" do
      create(:support_zammad_organization, customer: customer, zammad_organization_id: 77)

      expect(described_class.organization_id_for(customer)).to eq(77)
      expect(WebMock).not_to have_requested(:post, %r{/api/v1/organizations})
    end

    it "creates a shared organization and persists the id" do
      stub_zammad(:post, "/api/v1/organizations?expand=true", status: 201, body: { id: 15, name: "Acme (#{customer.id})", shared: true })

      expect(described_class.organization_id_for(customer)).to eq(15)
      expect(Support::ZammadOrganization.find_by!(customer_id: customer.id).zammad_organization_id).to eq(15)
      expect(WebMock).to have_requested(:post, "#{zammad_url}/api/v1/organizations?expand=true").with { |req|
        json = JSON.parse(req.body)
        req.headers["Authorization"].to_s.start_with?("Token ") &&
          req.headers["Authorization"].include?(zammad_token) &&
          json["name"] == "Acme (#{customer.id})" &&
          json["shared"] == true
      }
    end

    it "writes nothing locally when Zammad is unreachable" do
      stub_zammad(:post, "/api/v1/organizations?expand=true", status: 503, body: { error: "down" })

      expect { described_class.organization_id_for(customer) }.to raise_error(Support::Zammad::Error)
      expect(Support::ZammadOrganization.count).to eq(0)
    end
  end

  describe ".user_id_for" do
    before do
      create(:support_zammad_organization, customer: customer, zammad_organization_id: 15)
      stub_request(:get, %r{\A#{Regexp.escape(zammad_url)}/api/v1/roles\?})
        .to_return(status: 200, body: [
          { id: 1, name: "Admin" }, { id: 2, name: "Agent" }, { id: 3, name: "Customer" }
        ].to_json, headers: { "Content-Type" => "application/json" })
    end

    it "re-verifies a stored user id without searching or creating" do
      create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
      stub_zammad(:get, "/api/v1/users/201?expand=true", body: {
        id: 201, email: admin.email, organization_id: 15, organization_ids: [], role_ids: [ 3 ]
      })

      expect(described_class.user_id_for(admin)).to eq(201)
      expect(WebMock).not_to have_requested(:get, %r{/api/v1/users/search})
      expect(WebMock).not_to have_requested(:post, %r{/api/v1/users})
    end

    it "refuses a stored user id that Zammad has since promoted to Agent" do
      create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
      stub_zammad(:get, "/api/v1/users/201?expand=true", body: {
        id: 201, email: admin.email, organization_id: 15, organization_ids: [], role_ids: [ 2, 3 ]
      })

      expect { described_class.user_id_for(admin) }.to raise_error(Support::Zammad::IdentityConflict)
    end

    it "refuses a stored user id that Zammad has moved to another organization" do
      create(:support_zammad_user, customer: customer, user: admin, zammad_user_id: 201)
      stub_zammad(:get, "/api/v1/users/201?expand=true", body: {
        id: 201, email: admin.email, organization_id: 3, organization_ids: [], role_ids: [ 3 ]
      })

      expect { described_class.user_id_for(admin) }.to raise_error(Support::Zammad::IdentityConflict)
    end

    it "trusts role_ids over a partial expanded roles list" do
      stub_zammad_search("users", query: "email:ada@example.com", body: [
        { id: 88, email: admin.email, organization_id: 15, organization_ids: [ 15 ], roles: [ "Customer" ], role_ids: [ 2, 3 ] }
      ])

      expect { described_class.user_id_for(admin) }.to raise_error(Support::Zammad::IdentityConflict)
      expect(Support::ZammadUser.count).to eq(0)
    end

    it "refuses a user whose role_ids are missing" do
      stub_zammad_search("users", query: "email:ada@example.com", body: [
        { id: 88, email: admin.email, organization_id: 15, organization_ids: [ 15 ], roles: [ "Customer" ] }
      ])

      expect { described_class.user_id_for(admin) }.to raise_error(Support::Zammad::IdentityConflict)
    end

    it "creates a Customer-role user in the shared org" do
      stub_zammad_search("users", query: "email:ada@example.com", body: [])
      stub_zammad(:post, "/api/v1/users?expand=true", status: 201, body: {
        id: 201, email: admin.email, organization_id: 15, roles: [ "Customer" ]
      })

      expect(described_class.user_id_for(admin)).to eq(201)
      expect(Support::ZammadUser.find_by!(user_id: admin.id).zammad_user_id).to eq(201)
      expect(WebMock).to have_requested(:post, "#{zammad_url}/api/v1/users?expand=true").with { |req|
        json = JSON.parse(req.body)
        req.headers["Authorization"].include?(zammad_token) &&
          json["email"] == admin.email &&
          json["organization_id"] == 15 &&
          json["roles"] == [ "Customer" ]
      }
    end

    it "reuses a clean Customer-role user already in this org" do
      stub_zammad_search("users", query: "email:ada@example.com", body: [
        { id: 88, email: admin.email, organization_id: 15, organization_ids: [ 15 ], role_ids: [ 3 ] }
      ])

      expect(described_class.user_id_for(admin)).to eq(88)
      expect(Support::ZammadUser.find_by!(user_id: admin.id).zammad_user_id).to eq(88)
      expect(WebMock).not_to have_requested(:put, %r{/api/v1/users/})
    end

    it "places a Customer-role user with no organization into this org" do
      stub_zammad_search("users", query: "email:ada@example.com", body: [
        { id: 88, email: admin.email, organization_id: nil, organization_ids: [], role_ids: [ 3 ] }
      ])
      stub_zammad(:put, "/api/v1/users/88?expand=true", status: 200, body: {
        id: 88, email: admin.email, organization_id: 15, organization_ids: [ 15 ], roles: [ "Customer" ]
      })

      expect(described_class.user_id_for(admin)).to eq(88)
      expect(WebMock).to have_requested(:put, "#{zammad_url}/api/v1/users/88?expand=true")
    end

    it "refuses to reuse an Agent and does not write to Zammad" do
      stub_zammad_search("users", query: "email:ada@example.com", body: [
        { id: 88, email: admin.email, organization_id: 15, organization_ids: [ 15 ], role_ids: [ 2 ] }
      ])

      expect { described_class.user_id_for(admin) }.to raise_error(Support::Zammad::IdentityConflict)
      expect(Support::ZammadUser.count).to eq(0)
      expect(WebMock).not_to have_requested(:put, %r{/api/v1/users/})
      expect(WebMock).not_to have_requested(:post, %r{/api/v1/users})
    end

    it "refuses to reuse an Admin and does not write to Zammad" do
      stub_zammad_search("users", query: "email:ada@example.com", body: [
        { id: 88, email: admin.email, organization_id: 15, organization_ids: [ 15 ], role_ids: [ 1 ] }
      ])

      expect { described_class.user_id_for(admin) }.to raise_error(Support::Zammad::IdentityConflict)
      expect(Support::ZammadUser.count).to eq(0)
      expect(WebMock).not_to have_requested(:put, %r{/api/v1/users/})
      expect(WebMock).not_to have_requested(:post, %r{/api/v1/users})
    end

    it "refuses a Customer-role user that belongs to another organization" do
      stub_zammad_search("users", query: "email:ada@example.com", body: [
        { id: 88, email: admin.email, organization_id: 3, organization_ids: [ 3 ], role_ids: [ 3 ] }
      ])

      expect { described_class.user_id_for(admin) }.to raise_error(Support::Zammad::IdentityConflict)
      expect(Support::ZammadUser.count).to eq(0)
      expect(WebMock).not_to have_requested(:put, %r{/api/v1/users/})
    end

    it "resolves role names from role_ids when the expanded roles attribute is absent" do
      stub_zammad_search("users", query: "email:ada@example.com", body: [
        { id: 88, email: admin.email, organization_id: 15, organization_ids: [ 15 ], role_ids: [ 2 ] }
      ])

      expect { described_class.user_id_for(admin) }.to raise_error(Support::Zammad::IdentityConflict)
      expect(WebMock).not_to have_requested(:put, %r{/api/v1/users/})
    end

    it "writes nothing locally when user create fails" do
      stub_zammad_search("users", query: "email:ada@example.com", body: [])
      stub_zammad(:post, "/api/v1/users?expand=true", status: 500, body: { error: "boom" })

      expect { described_class.user_id_for(admin) }.to raise_error(Support::Zammad::Error)
      expect(Support::ZammadUser.count).to eq(0)
    end
  end
end
