# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Journey start URL", type: :request do
  let(:customer) { create(:customer) }

  include_context "student course association"

  let!(:student_page) { student_journey_page(audience_public: true, audience_member: true) }

  def start_path(key) = "/#{customer.id}/journeys/#{key}"

  it "opens a launched public journey's first public page" do
    journey = create(:journey, :launched, customer: customer, audience_admin: false, audience_public: true)

    get start_path(journey.key)

    expect(response).to have_http_status(:see_other)
    expect(response.location).to end_with("/#{customer.id}/page/#{student_page.public_uuid}")
  end

  it "opens an admin journey's first page on the entries area" do
    journey = create(:journey, :launched, customer: customer)
    sign_in create(:user, :admin, customer: customer)

    get start_path(journey.key)

    expect(response).to have_http_status(:see_other)
    location = Addressable::URI.parse(response.location)
    expect(location.path).to eq(new_admin_entity_entry_path(customer.id, student_entity))
    expect(location.query_values).to eq("page" => student_page.id.to_s)
  end

  it "is unavailable for a draft, unknown or other tenant's journey" do
    draft = create(:journey, customer: customer, audience_public: true)
    foreign = create(:journey, :launched, audience_public: true)

    [draft.key, "nope", foreign.key].each do |key|
      get start_path(key)

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include(I18n.t("journeys.runtime.unavailable"))
    end
  end

  it "is unavailable when the visitor's audience isn't in the journey" do
    journey = create(:journey, :launched, customer: customer)

    get start_path(journey.key)

    expect(response).to have_http_status(:not_found)
  end

  it "sends an anonymous visitor on a member journey to sign in" do
    journey = create(:journey, :launched, customer: customer, audience_admin: false, audience_member: true)

    get start_path(journey.key)

    expect(response).to redirect_to(new_user_session_path)
    expect(flash[:alert]).to eq(I18n.t("auth.flash.sign_in_first"))
  end

  describe "anonymous bounce onto the sign-in page" do
    let(:auth_module) { find_or_create_feature_module!("authentication") }
    let!(:member_journey) do
      create(:journey, :launched, customer: customer, audience_admin: false, audience_member: true)
    end

    def bounce!
      get start_path(member_journey.key)
      expect(response).to redirect_to(new_user_session_path)
    end

    def set_signup(enabled)
      ensure_customer_feature_module(customer, auth_module, status: :active)
      FeatureModules::CustomerAssignment.find_by!(
        customer_id: customer.id, feature_module_id: auth_module.id
      ).update!(configuration: { "allow_registration" => enabled }.to_json)
    end

    def create_account_href(path)
      %(href="#{path}")
    end

    it "offers the workspace's member sign-up and never the new-workspace link" do
      set_signup(true)
      Authentication::PlatformSettings.instance.update!(allow_customer_signup: true)
      bounce!

      follow_redirect!

      expect(response.body).to include(I18n.t("auth.flash.sign_in_first"))
      expect(response.body).to include(create_account_href(new_user_registration_path(customer_id: customer.id)))
      expect(response.body).not_to include(create_account_href(new_customer_registration_path))
    end

    it "hides both sign-up links when that workspace's sign-up is disabled" do
      set_signup(false)
      Authentication::PlatformSettings.instance.update!(allow_customer_signup: true)
      bounce!

      follow_redirect!

      expect(response.body).not_to include(create_account_href(new_user_registration_path(customer_id: customer.id)))
      expect(response.body).not_to include(create_account_href(new_customer_registration_path))
      expect(response.body).not_to include(I18n.t("auth.sessions.create_account_link"))
    end

    it "falls back to the platform workspace link when the return path names an inactive customer" do
      set_signup(true)
      Authentication::PlatformSettings.instance.update!(allow_customer_signup: true)
      bounce!
      customer.soft_delete

      get new_user_session_path

      expect(response.body).to include(create_account_href(new_customer_registration_path))
      expect(response.body).not_to include(create_account_href(new_user_registration_path(customer_id: customer.id)))
    end

    it "signs a confirmed member in and resumes the journey on its first member page" do
      member = create(:user, :member, customer: customer, password: "password123")
      bounce!

      post user_session_path, params: { user: { email: member.email, password: "password123" } }

      expect(response).to redirect_to(start_path(member_journey.key))

      follow_redirect!
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(member_page_path(customer_id: customer.id, id: student_page.id))

      follow_redirect!
      expect(response).to have_http_status(:ok)
    end
  end

  it "doesn't route keys outside the action key format" do
    get "/#{customer.id}/journeys/Bad-Key"

    expect(response).to have_http_status(:not_found)
  end

  describe "a public-only two-page person then gift journey" do
    let(:person_model) { EntityDefinitions::Capabilities::PERSON_MODEL }

    before { enable_module!("authentication", customer).set_extendable_model!(person_model, true) }

    let(:donor_entity) do
      create(:entity, customer: customer, name: "Donor", display_label: "Donor", extended_model: person_model,
                      property_schema: [{ "name" => "Phone", "name_slug" => "phone", "html_type" => "text" }].to_json)
    end
    let(:gift_entity) do
      create(:entity, customer: customer, name: "Donation", display_label: "Donation",
                      property_schema: [{ "name" => "Amount", "name_slug" => "amount", "html_type" => "number" }].to_json)
    end
    let!(:details_page) do
      journey_page(donor_entity, action_key: "donor_details", fields: [journey_text_field("phone")],
                                 audience_admin: false, audience_public: true)
    end
    let(:gift_audiences) { { audience_admin: false, audience_member: true, audience_public: true } }
    let!(:gift_page) do
      journey_page(gift_entity, action_key: "donor_gift", fields: [journey_text_field("amount")],
                                 **gift_audiences)
    end
    let(:page_steps) do
      [
        { "key" => "details", "kind" => "create", "action_key" => "donor_details" },
        { "key" => "gift", "kind" => "relate", "action_key" => "donor_gift", "inputs" => { "donor" => "details" } }
      ]
    end
    let!(:donation_journey) do
      create(:journey, :launched, customer: customer, audience_admin: false, audience_public: true,
                                  definition: { "steps" => page_steps + [
                                    { "key" => "finish", "kind" => "finish", "target" => { "kind" => "record", "step" => "gift" } }
                                  ] }.to_json)
    end

    it "sends a signed-in member to the gift page's member URL" do
      sign_in create(:user, :member, customer: customer)

      get start_path(donation_journey.key)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(member_page_path(customer_id: customer.id, id: gift_page.id))
    end

    it "is unavailable to a member when the gift page has no member audience" do
      gift_page.update!(audience_member: false)
      sign_in create(:user, :member, customer: customer)

      get start_path(donation_journey.key)

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include(I18n.t("journeys.runtime.unavailable"))
    end

    it "is unavailable to a member on a three-step journey" do
      donation_journey.update!(definition: { "steps" => page_steps + [
        { "key" => "extra", "kind" => "create", "action_key" => "donor_extra" },
        { "key" => "finish", "kind" => "finish", "target" => { "kind" => "record", "step" => "gift" } }
      ] }.to_json)
      sign_in create(:user, :member, customer: customer)

      get start_path(donation_journey.key)

      expect(response).to have_http_status(:not_found)
    end

    it "is unavailable to an admin" do
      sign_in create(:user, :admin, customer: customer)

      get start_path(donation_journey.key)

      expect(response).to have_http_status(:not_found)
    end

    it "opens the first public page for an anonymous visitor" do
      get start_path(donation_journey.key)

      expect(response).to have_http_status(:see_other)
      expect(response.location).to end_with("/#{customer.id}/page/#{details_page.public_uuid}")
    end

    it "does not send another tenant's member to this workspace's member gift page" do
      foreign = create(:user, :member, customer: create(:customer))
      expect(EntityAttributeAudience.for_user(foreign, customer_id: customer.id)).to eq(EntityAttributeAudience::PUBLIC)

      sign_in foreign
      get start_path(donation_journey.key)

      expect(controller.send(:page_runtime_audience)).to eq(EntityAttributeAudience::PUBLIC)
      expect(response).to have_http_status(:see_other)
      expect(response.location).to end_with("/#{customer.id}/page/#{details_page.public_uuid}")
      expect(response).not_to redirect_to(member_page_path(customer_id: customer.id, id: gift_page.id))
    end
  end
end
