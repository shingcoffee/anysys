# frozen_string_literal: true

require "rails_helper"

# A two-page public donation journey: the visitor gives details on a Donor
# person page (sign-up processing), then a gift on a member-owned Donation
# whose owner is locked from that run. AssembleJourney with the donor
# fixtures is the launched journey under test.
RSpec.describe "Public donation journey", type: :request do
  around { |example| perform_enqueued_jobs { example.run } }

  let_it_be(:customer) { create(:customer) }
  let_it_be(:other_customer) { create(:customer) }
  let_it_be(:admin) { create(:user, :admin, customer: customer) }
  let_it_be(:domain) { create(:entity_domain, customer: customer, name: "Charity") }

  let_it_be(:assembled) { assemble_donor_workspace!(customer, admin, domain) }
  let_it_be(:journey) { assembled.fetch(:journey) }
  let_it_be(:details_page) { assembled.fetch(:details_page) }
  let_it_be(:gift_page) { assembled.fetch(:gift_page) }
  let_it_be(:donor_entity) { assembled.fetch(:donor_entity) }
  let_it_be(:donation_entity) { assembled.fetch(:donation_entity) }
  let_it_be(:campaign) { assembled.fetch(:campaign) }
  let_it_be(:owner_slug) { assembled.fetch(:owner_slug) }

  before do
    stub_member_quota_allow!
    allow(Authentication::UniformTiming).to receive(:pad)
    Authentication::Throttle.reset_store!
    ActionMailer::Base.deliveries.clear
  end

  after { Authentication::Throttle.reset_store! }

  def doc = Nokogiri::HTML(response.body)
  def donor_rows = EntityEntry.where(customer_id: customer.id, entity_id: donor_entity.id)
  def donation_rows = EntityEntry.where(customer_id: customer.id, entity_id: donation_entity.id)
  def run_for(token) = JourneyRun.find_by(token_digest: JourneyRun.digest_for(token))

  def start_path = "/#{customer.id}/journeys/#{journey.key}"
  def page_path(page) = "/#{customer.id}/page/#{page.public_uuid}"

  def identity_for(email, first_name:, last_name:)
    { first_name: first_name, last_name: last_name, email: email }
  end

  def open_start
    get start_path
    expect(response).to have_http_status(:see_other)
    expect(response.location).to end_with(page_path(details_page))
    follow_redirect!
    expect(response).to have_http_status(:ok)
  end

  def post_details(identity)
    post page_path(details_page), params: { identity: identity }
  end

  def redirect_shape
    location = Addressable::URI.parse(response.location)
    { status: response.status, path: location.path, notice: flash[:notice] }
  end

  def run_token_from_redirect
    location = Addressable::URI.parse(response.location)
    expect(response).to be_redirect
    expect(location.path).to eq(page_path(gift_page))
    token = location.query_values["run"]
    expect(token).to be_present
    token
  end

  def gift_params(extra = {})
    { campaign: campaign.id.to_s, amount: "25", message: "For the drive" }.merge(extra)
  end

  def post_gift(token = nil, extra = {})
    params = { entity: gift_params(extra) }
    params[:_run] = token if token
    post page_path(gift_page), params: params
  end

  def expect_gift_html_hides(*names)
    follow_redirect!
    expect(response).to have_http_status(:ok)
    expect(doc.at_css("[data-role='locked-inputs']")).to be_nil
    names.each { |name| expect(response.body).not_to include(name) }
  end

  def last_donation = donation_rows.order(:id).last

  def owner_id_of(donation)
    donation.data_json[owner_slug].to_s
  end

  def member_donation_ids(user)
    People::Ownership.scope(
      donation_entity, viewer: user, audience: EntityAttributeAudience::MEMBER, customer_id: customer.id
    ).pluck(:id)
  end

  def mail_confirmation_token
    mail = ActionMailer::Base.deliveries.last
    expect(mail).to be_present
    body = mail.text_part&.body.to_s
    body = mail.body.to_s if body.blank?
    token = body[/confirmation_token=([^"&\s]+)/, 1]
    expect(token).to be_present
    token
  end

  def confirm_from_mail(user)
    token = mail_confirmation_token
    reset!
    get "/auth/confirmation", params: { confirmation_token: token }
    expect(user.reload.confirmed_at).to be_present
    expect(controller.user_signed_in?).to be(true)
    expect(controller.current_user).to eq(user)
  end

  def confirm_with_fresh_token(user)
    raw, hashed = Devise.token_generator.generate(Authentication::User, :confirmation_token)
    user.update_columns(confirmation_token: hashed, confirmation_sent_at: Time.current)
    reset!
    get "/auth/confirmation", params: { confirmation_token: raw }
    expect(user.reload.confirmed_at).to be_present
    expect(controller.user_signed_in?).to be(true)
    expect(controller.current_user).to eq(user)
  end

  def sign_in_member(member)
    reset!
    post user_session_path, params: { user: { email: member.email, password: "password123" } }
    expect(controller.user_signed_in?).to be(true)
    expect(controller.current_user).to eq(member)
  end

  def walk_details(identity)
    open_start
    post_details(identity)
    token = run_token_from_redirect
    [token, redirect_shape]
  end

  it "registers a new email, hides the donor on the gift page, and links the donation after confirm" do
    identity = identity_for("new-donor@example.com", first_name: "Newdon", last_name: "Freshly")

    open_start
    expect { post_details(identity) }.to change(Authentication::User, :count).by(1)
      .and change(donor_rows, :count).by(1)
    token = run_token_from_redirect
    expect(flash[:notice]).to eq(I18n.t("public_views.flash.outcomes.registration_pending"))
    expect(run_for(token)).to have_attributes(customer_id: customer.id, journey_id: journey.id)

    user = Authentication::User.find_by_normalized_email(identity[:email])
    donor = donor_rows.order(:id).last
    expect(donor.user_id).to be_nil
    expect(donor.data_json).to include("first_name" => "Newdon", "last_name" => "Freshly", "email" => identity[:email])
    expect(People::PendingClaim.find_by!(user_id: user.id)).to have_attributes(
      entity_entry_id: donor.id, created_user: true
    )

    expect_gift_html_hides("Newdon", "Freshly")
    expect { post_gift(token) }.to change(donation_rows, :count).by(1)
    donation = last_donation
    expect(owner_id_of(donation)).to eq(donor.id.to_s)
    expect(People::PendingClaim.find_by!(user_id: user.id).entity_entry_id).to eq(donor.id)

    confirm_from_mail(user)
    expect(donor.reload.user_id).to eq(user.id)
    expect(member_donation_ids(user)).to eq([donation.id])
  end

  it "reuses an existing member's Donor, leaves its data, and hides their name on the gift page" do
    member = create(:user, :member, customer: customer, email: "existing-donor@example.com",
                    first_name: "Adalovelace", last_name: "Keptname", password: "password123")
    donor = create(:entity_entry, :with_data, customer: customer, entity: donor_entity, user: member,
                   entry_data: { "first_name" => "Adalovelace", "last_name" => "Keptname", "email" => member.email })
    snapshot = donor.data_json.dup
    typed = identity_for(member.email, first_name: "Typedname", last_name: "Forgedname")

    expect { walk_details(typed) }.not_to change(donor_rows, :count)
    token = Addressable::URI.parse(response.location).query_values["run"]
    expect(redirect_shape).to include(
      path: page_path(gift_page),
      notice: I18n.t("public_views.flash.outcomes.registration_pending")
    )
    expect(donor.reload.data_json).to eq(snapshot)
    expect(donor_rows.select { |entry| entry.data_json["email"] == member.email }.map(&:id)).to eq([donor.id])
    expect(run_for(token).records["details"]).to eq([donor.id.to_s])

    expect_gift_html_hides("Adalovelace", "Keptname", "Typedname", "Forgedname")
    expect { post_gift(token) }.to change(donation_rows, :count).by(1)
    donation = last_donation
    expect(owner_id_of(donation)).to eq(donor.id.to_s)

    sign_in_member(member)
    expect(donor.reload.user_id).to eq(member.id)
    expect(member_donation_ids(member)).to eq([donation.id])
  end

  it "creates an unlinked Donor in this workspace for another workspace's email" do
    person_model = EntityDefinitions::Capabilities::PERSON_MODEL
    enable_module!("authentication", other_customer).set_extendable_model!(person_model, true)
    foreign = create(:user, :member, customer: other_customer, email: "other-workspace@example.com",
                     first_name: "Foreigna", last_name: "Keptabroad", password: "password123")
    foreign_entity = create(:entity, customer: other_customer, name: "Donor", extended_model: person_model,
                            property_schema: [{ "name" => "Phone", "name_slug" => "phone", "html_type" => "tel" }].to_json)
    foreign_donor = create(:entity_entry, :with_data, customer: other_customer, entity: foreign_entity, user: foreign,
                           entry_data: { "first_name" => "Foreigna", "last_name" => "Keptabroad", "email" => foreign.email })
    foreign_snapshot = foreign_donor.data_json.dup

    identity = identity_for(foreign.email, first_name: "Newdon", last_name: "Freshly")
    token, = walk_details(identity)
    expect(Authentication::User.find_by_normalized_email(foreign.email)).to eq(foreign)
    expect(People::PendingClaim.find_by(user_id: foreign.id)).to be_nil

    donor = donor_rows.order(:id).last
    expect(donor.user_id).to be_nil
    expect(donor.customer_id).to eq(customer.id)
    expect(donor.data_json).to include("first_name" => "Newdon", "email" => foreign.email)

    expect_gift_html_hides("Newdon", "Freshly", "Foreigna", "Keptabroad")
    expect { post_gift(token) }.to change(donation_rows, :count).by(1)
    donation = last_donation
    expect(owner_id_of(donation)).to eq(donor.id.to_s)

    expect(foreign.reload).to have_attributes(customer_id: other_customer.id, first_name: "Foreigna")
    expect(foreign_donor.reload.data_json).to eq(foreign_snapshot)
    expect(foreign_donor.user_id).to eq(foreign.id)
    expect(member_donation_ids(foreign)).to eq([])
    expect(
      People::Ownership.scope(
        foreign_entity, viewer: foreign, audience: EntityAttributeAudience::MEMBER, customer_id: other_customer.id
      ).pluck(:id)
    ).to eq([foreign_donor.id])
  end

  it "refuses step 2 without a run and ignores a posted owner on a valid run" do
    victim = create(:entity_entry, :with_data, customer: customer, entity: donor_entity,
                    entry_data: { "first_name" => "Victimdonor", "last_name" => "Hiddenone", "email" => "victim@example.com" })

    get page_path(gift_page)
    expect(response.body).not_to include("Victimdonor")
    expect { post_gift(nil, owner_slug => victim.id.to_s) }.not_to change(donation_rows, :count)
    expect(flash[:alert]).to eq(I18n.t("common.errors.dynamic.sign_in_required"))

    identity = identity_for("posted-owner@example.com", first_name: "Newdon", last_name: "Freshly")
    token, = walk_details(identity)
    donor = donor_rows.order(:id).last
    expect(donor.id).not_to eq(victim.id)

    expect { post_gift(token, owner_slug => victim.id.to_s) }.to change(donation_rows, :count).by(1)
    expect(owner_id_of(last_donation)).to eq(donor.id.to_s)
    expect(owner_id_of(last_donation)).not_to eq(victim.id.to_s)
  end

  it "sends a signed-in donor straight to the gift page and saves the gift as theirs" do
    member = create(:user, :member, customer: customer, email: "returning-donor@example.com",
                    first_name: "Returna", last_name: "Giver", password: "password123")
    donor = create(:entity_entry, :with_data, customer: customer, entity: donor_entity, user: member,
                   entry_data: { "first_name" => "Returna", "last_name" => "Giver", "email" => member.email })
    victim = create(:entity_entry, :with_data, customer: customer, entity: donor_entity,
                    entry_data: { "first_name" => "Victimdonor", "last_name" => "Hiddenone", "email" => "victim2@example.com" })
    sign_in_member(member)

    get start_path
    expect(response).to redirect_to(member_page_path(customer_id: customer.id, id: gift_page.id))
    follow_redirect!
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("Victimdonor")

    expect { post_gift(nil, owner_slug => victim.id.to_s) }.to change(donation_rows, :count).by(1)
    expect(owner_id_of(last_donation)).to eq(donor.id.to_s)
    expect(member_donation_ids(member)).to eq([last_donation.id])
  end

  it "reuses the pending-claim Donor for a second gift from the same unconfirmed email" do
    identity = identity_for("twice-donor@example.com", first_name: "Newdon", last_name: "Freshly")

    first_token, = walk_details(identity)
    user = Authentication::User.find_by_normalized_email(identity[:email])
    donor = donor_rows.order(:id).last
    post_gift(first_token)
    first = last_donation
    expect(owner_id_of(first)).to eq(donor.id.to_s)

    reset!
    second_token = nil
    expect { second_token, = walk_details(identity) }.not_to change(donor_rows, :count)
    expect { post_gift(second_token) }.to change(donation_rows, :count).by(1)
    second = last_donation
    expect(owner_id_of(second)).to eq(donor.id.to_s)
    expect(donation_rows.map { |row| owner_id_of(row) }.uniq).to eq([donor.id.to_s])
    expect(People::PendingClaim.find_by!(user_id: user.id).entity_entry_id).to eq(donor.id)
    expect(donor.reload.user_id).to be_nil
  end

  it "keeps an expired created_user claim that owns a donation and still links it on confirm" do
    identity = identity_for("expired-donor@example.com", first_name: "Newdon", last_name: "Freshly")
    token, = walk_details(identity)
    user = Authentication::User.find_by_normalized_email(identity[:email])
    donor = donor_rows.order(:id).last
    post_gift(token)
    donation = last_donation
    claim = People::PendingClaim.find_by!(user_id: user.id)

    travel_to(People::Claim::TTL.from_now + 1.minute) do
      People::ExpirePendingClaimsJob.perform_now

      expect(People::PendingClaim.find(claim.id)).to eq(claim)
      expect(EntityEntry.find(donor.id)).to eq(donor)
      expect(Authentication::User.find(user.id)).to eq(user)
      expect(donation_rows.find(donation.id)).to eq(donation)

      confirm_with_fresh_token(user)
      expect(donor.reload.user_id).to eq(user.id)
      expect(People::PendingClaim.find_by(id: claim.id)).to be_nil
      expect(member_donation_ids(user)).to eq([donation.id])
    end
  end

  it "does not let a run from this workspace bind another workspace's Donor" do
    person_model = EntityDefinitions::Capabilities::PERSON_MODEL
    enable_module!("authentication", other_customer).set_extendable_model!(person_model, true)
    foreign_entity = create(:entity, customer: other_customer, name: "Donor", extended_model: person_model,
                            property_schema: [{ "name" => "Phone", "name_slug" => "phone", "html_type" => "tel" }].to_json)
    foreign_donor = create(:entity_entry, :with_data, customer: other_customer, entity: foreign_entity,
                           entry_data: { "first_name" => "Elsewher", "last_name" => "Notours",
                                         "email" => "else@example.com" })

    identity = identity_for("tenant-a@example.com", first_name: "Newdon", last_name: "Freshly")
    token, = walk_details(identity)
    donor = donor_rows.order(:id).last

    expect { post_gift(token, owner_slug => foreign_donor.id.to_s) }.to change(donation_rows, :count).by(1)
    donation = last_donation
    expect(owner_id_of(donation)).to eq(donor.id.to_s)
    expect(owner_id_of(donation)).not_to eq(foreign_donor.id.to_s)
    expect(foreign_donor.reload.data_json["first_name"]).to eq("Elsewher")
    expect(EntityEntry.where(customer_id: other_customer.id, entity_id: foreign_entity.id)).to eq([foreign_donor])
  end

  def assemble_donor_workspace!(customer, admin, domain)
    enable_authentication_signup!(customer)
    ctx = Operations::Context.new(customer: customer, actor: admin, channel: "assistant")
    outcome = Operations::Activities::Execute.call(
      operation: "create_entity", context: ctx, input: donor_entities(domain: domain.name)
    )
    raise "create_entity refused: #{outcome.violations.map(&:as_json)}" unless outcome.status == "succeeded"

    entities = outcome.data["created"].to_h { |row| [row["name"], { "id" => row["id"] }] }
    flows = AiAssistant::Subsystems::Flows.new(donor_flows)
    brief = AiAssistant::Subsystems::Brief.new(donor_brief)
    result = AiAssistant::Subsystems::AssembleJourney.call(
      customer: customer, domain: domain, flows: flows, brief: brief,
      journey: flows.journey("give_donation"), entities: entities, built: {}
    )
    raise "assemble refused: #{result.errors}" unless result.ok && result.errors.blank?
    raise "launch blocked: #{Journeys::LaunchChecks.new(result.journey).errors}" if Journeys::LaunchChecks.new(result.journey).errors.any?

    result.journey.update!(status: :launched)
    donor_entity = Entity.find(entities.fetch("Donor").fetch("id"))
    donation_entity = Entity.find(entities.fetch("Donation").fetch("id"))
    campaign_entity = Entity.find(entities.fetch("Campaign").fetch("id"))
    campaign = create(:entity_entry, :with_data, customer: customer, entity: campaign_entity,
                      entry_data: { "campaign_name" => "Winter Drive", "goal" => "5000" })
    owner = People::Ownership.owner_reference(donation_entity)
    raise "donation is not owned" unless owner

    {
      journey: result.journey,
      details_page: Page.find(result.pages.fetch("details")),
      gift_page: Page.find(result.pages.fetch("gift")),
      donor_entity: donor_entity,
      donation_entity: donation_entity,
      campaign: campaign,
      owner_slug: owner.slug
    }
  end
end
