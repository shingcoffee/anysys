# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::Maintenance::Platform::PageSkeletons", type: :request do
  let!(:platform_customer) { ensure_platform_customer(name: "Platform Owner") }
  let(:platform_owner)     { find_or_create_platform_owner }

  let(:other_customer) { create(:customer, name: "Other Corp") }
  let(:admin_user)     { create(:user, :admin, customer: other_customer, email: "admin@ps.test", password: "password123") }
  let(:member_user)    { create(:user, :member, customer: other_customer, email: "member@ps.test", password: "password123") }
  let(:platform_admin_user) do
    create(:user, :admin, customer: platform_customer, email: "platform-admin@ps.test", password: "password123")
  end

  def index_path(cid = platform_customer.id)
    admin_maintenance_platform_page_skeletons_path(cid)
  end

  def new_path(cid = platform_customer.id)
    new_admin_maintenance_platform_page_skeleton_path(cid)
  end

  def edit_path(key, cid = platform_customer.id)
    edit_admin_maintenance_platform_page_skeleton_path(cid, key)
  end

  def update_path(key, cid = platform_customer.id)
    admin_maintenance_platform_page_skeleton_path(cid, key)
  end

  def preview_path(key, cid = platform_customer.id)
    preview_admin_maintenance_platform_page_skeleton_path(cid, key)
  end

  def create_skeleton(attrs = {})
    defaults = {
      key: "style_#{SecureRandom.hex(3)}",
      name: "Test Style",
      description: "A test skeleton",
      source_style: "spotlight",
      category: "general",
      frame: "auto",
      tokens: PageSkeletons::Tokens::DEFAULTS,
      position: 0,
      archived: false
    }
    PageSkeleton.create!(defaults.merge(attrs))
  end

  def skeleton_params(overrides = {})
    {
      page_skeleton: {
        key: "custom_style",
        name: "Custom Style",
        description: "A custom page skeleton",
        category: "general",
        frame: "auto",
        position: 10,
        archived: false,
        tokens: PageSkeletons::Tokens::DEFAULTS
      }.merge(overrides)
    }
  end

  before do
    allow(PageSkeletons::Seeds).to receive(:sync!)
  end

  let(:guard_path) { index_path }

  it_behaves_like "a platform-owner-guarded GET"

  describe "GET new — auth guards" do
    let(:guard_path) { new_path }

    it_behaves_like "a platform-owner-guarded GET"
  end

  describe "POST create — auth guards" do
    let(:guard_path) { index_path }

    it_behaves_like "a platform-owner-guarded request", :post
  end

  describe "GET edit — auth guards" do
    let!(:skeleton) { create_skeleton(key: "guard_edit") }
    let(:guard_path) { edit_path(skeleton.key) }

    it_behaves_like "a platform-owner-guarded GET"
  end

  describe "PATCH update — auth guards" do
    let!(:skeleton) { create_skeleton(key: "guard_update") }
    let(:guard_path) { update_path(skeleton.key) }

    it_behaves_like "a platform-owner-guarded request", :patch
  end

  describe "GET preview — auth guards" do
    let!(:skeleton) { create_skeleton(key: "guard_preview") }
    let(:guard_path) { preview_path(skeleton.key) }

    it_behaves_like "a platform-owner-guarded GET"
  end

  context "as non-owner admin of another customer" do
    before { sign_in admin_user }

    it "is denied on every action on its own tenant path" do
      skeleton = create_skeleton(key: "other_tenant")
      [
        [:get, index_path(other_customer.id)],
        [:get, new_path(other_customer.id)],
        [:post, index_path(other_customer.id)],
        [:get, edit_path(skeleton.key, other_customer.id)],
        [:patch, update_path(skeleton.key, other_customer.id)],
        [:get, preview_path(skeleton.key, other_customer.id)]
      ].each do |verb, path|
        public_send(verb, path, params: skeleton_params)
        expect([302, 303, 401, 403, 404]).to include(response.status), "#{verb} #{path} => #{response.status}"
      end
    end

    it "is denied on the platform customer path" do
      get index_path
      expect(response).to have_http_status(:redirect).or have_http_status(:forbidden)
    end
  end

  context "as same-tenant admin under platform customer (non-owner)" do
    before { sign_in platform_admin_user }

    it "is denied on every action even on the platform customer's own CID" do
      expect(platform_admin_user.customer_id).to eq(platform_customer.id)
      expect(platform_admin_user.platform_owner?).to be(false)

      skeleton = create_skeleton(key: "platform_admin_denied")
      [
        [:get, index_path],
        [:get, new_path],
        [:post, index_path],
        [:get, edit_path(skeleton.key)],
        [:patch, update_path(skeleton.key)],
        [:get, preview_path(skeleton.key)]
      ].each do |verb, path|
        public_send(verb, path, params: skeleton_params)
        expect([302, 303, 401, 403, 404]).to include(response.status), "#{verb} #{path} => #{response.status}"
      end
    end
  end

  context "as member" do
    before { sign_in member_user }

    it "is denied on index of its own tenant path" do
      get index_path(other_customer.id)
      expect(response).to have_http_status(:redirect)
        .or have_http_status(:forbidden)
        .or have_http_status(:not_found)
    end

    it "is denied on the platform customer path" do
      get index_path
      expect(response).to have_http_status(:redirect).or have_http_status(:forbidden)
    end
  end

  context "as platform owner" do
    before { sign_in platform_owner }

    describe "GET /index" do
      it "returns 200 and syncs the seeded catalog" do
        get index_path
        expect(response).to have_http_status(:ok)
        expect(PageSkeletons::Seeds).to have_received(:sync!)
      end

      it "hides archived skeletons unless archived=1" do
        live = create_skeleton(key: "live_style", name: "Live Style", position: 1)
        archived = create_skeleton(key: "archived_style", name: "Archived Style", archived: true, position: 2)

        get index_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(live.key)
        expect(response.body).not_to include(archived.key)

        get index_path, params: { archived: "1" }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(live.key)
        expect(response.body).to include(archived.key)
      end

      it "filters by category when the value is in CATEGORIES" do
        general = create_skeleton(key: "general_style", category: "general")
        landing = create_skeleton(key: "landing_style", category: "landing")

        get index_path, params: { category: "landing" }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(landing.key)
        expect(response.body).not_to include(general.key)

        get index_path, params: { category: "not_a_category" }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(general.key)
        expect(response.body).to include(landing.key)
      end

      it "filters by case-insensitive query on name, key, and source_style" do
        by_name = create_skeleton(key: "alpha_one", name: "Indigo Soft", source_style: "classic")
        by_key = create_skeleton(key: "unique_key_xyz", name: "Other", source_style: "classic")
        by_style = create_skeleton(key: "beta_two", name: "Other", source_style: "SpotlightHero")
        missed = create_skeleton(key: "gamma_three", name: "Unrelated", source_style: "minimal")

        get index_path, params: { q: "INDIGO" }
        expect(response.body).to include(by_name.key)
        expect(response.body).not_to include(missed.key)

        get index_path, params: { q: "UNIQUE_KEY" }
        expect(response.body).to include(by_key.key)
        expect(response.body).not_to include(missed.key)

        get index_path, params: { q: "spotlighthero" }
        expect(response.body).to include(by_style.key)
        expect(response.body).not_to include(missed.key)
      end

      it "sanitizes LIKE metacharacters in the query" do
        create_skeleton(key: "safe_query", name: "100% style_name")
        get index_path, params: { q: "%'; DROP TABLE page_skeletons; --" }
        expect(response).to have_http_status(:ok)
        expect(PageSkeleton.table_exists?).to be true
        expect(PageSkeleton.find_by(key: "safe_query")).to be_present
      end
    end

    describe "GET /new" do
      it "returns 200" do
        get new_path
        expect(response).to have_http_status(:ok)
      end
    end

    describe "POST /create" do
      it "creates a skeleton and redirects to index" do
        expect {
          post index_path, params: skeleton_params
        }.to change(PageSkeleton, :count).by(1)

        expect(response).to redirect_to(index_path)
        expect(flash[:notice]).to eq(I18n.t("platform_page_skeletons.flash.created"))
        expect(PageSkeleton.find_by!(key: "custom_style")).to have_attributes(name: "Custom Style", category: "general")
      end

      it "re-renders new with 422 when params are invalid" do
        expect {
          post index_path, params: skeleton_params(key: "", name: "")
        }.not_to change(PageSkeleton, :count)

        expect(response).to have_http_status(:unprocessable_entity)
        expect(flash[:alert]).to eq(I18n.t("platform_page_skeletons.flash.save_failed"))
      end
    end

    describe "GET /edit" do
      it "returns 200 for an existing key" do
        skeleton = create_skeleton(key: "edit_me")
        get edit_path(skeleton.key)
        expect(response).to have_http_status(:ok)
      end
    end

    describe "PATCH /update" do
      let!(:skeleton) { create_skeleton(key: "immutable_key", name: "Before") }

      it "updates attributes and redirects to index" do
        patch update_path(skeleton.key), params: skeleton_params(name: "After", key: "immutable_key")
        expect(response).to redirect_to(index_path)
        expect(flash[:notice]).to eq(I18n.t("platform_page_skeletons.flash.updated"))
        expect(skeleton.reload.name).to eq("After")
      end

      it "cannot change the key" do
        patch update_path(skeleton.key), params: skeleton_params(key: "forged_key", name: "Still here")
        expect(PageSkeleton.find_by(key: "forged_key")).to be_nil
        expect(skeleton.reload.key).to eq("immutable_key")
      end

      it "re-renders edit with 422 when params are invalid" do
        patch update_path(skeleton.key), params: skeleton_params(key: skeleton.key, name: "")
        expect(response).to have_http_status(:unprocessable_entity)
        expect(flash[:alert]).to eq(I18n.t("platform_page_skeletons.flash.save_failed"))
        expect(skeleton.reload.name).to eq("Before")
      end
    end

    describe "GET /preview" do
      let!(:skeleton) { create_skeleton(key: "preview_me", frame: "spotlight") }

      it "returns 200" do
        get preview_path(skeleton.key)
        expect(response).to have_http_status(:ok)
      end

      it "whitelists the frame param and falls back to the skeleton frame" do
        get preview_path(skeleton.key), params: { frame: "classic" }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("classic")

        get preview_path(skeleton.key), params: { frame: "not_a_frame<script>" }
        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("not_a_frame")
        expect(response.body).to include("spotlight")
      end

      it "drops the preview bar in embed mode so pickers can frame the bare page" do
        get preview_path(skeleton.key)
        expect(response.body).to include(I18n.t("website.platform.preview.badge"))

        get preview_path(skeleton.key), params: { embed: "1" }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("data-page-skeleton-preview")
        expect(response.body).not_to include(I18n.t("website.platform.preview.badge"))
      end
    end
  end

  describe "PATCH entity_domains page_skeleton_key" do
    let(:domain) { create(:entity_domain, customer: platform_customer, name: "Academics") }

    it "lets the platform owner set a domain's page skeleton" do
      sign_in platform_owner
      skeleton = create_skeleton(key: "domain_default")

      patch admin_maintenance_entity_domain_path(platform_customer.id, domain),
            params: { entity_domain: { name: domain.name, color: domain.color, page_skeleton_key: skeleton.key } }

      expect(response).to have_http_status(:redirect)
      expect(domain.reload.page_skeleton_key).to eq(skeleton.key)
    end

    it "forbids a tenant admin on their own customer's domain routes" do
      tenant = create(:customer)
      admin = create(:user, :admin, customer: tenant, email: "tenant-admin@ps.test", password: "password123")
      tenant_domain = create(:entity_domain, customer: tenant, name: "Tenant domain")
      sign_in admin

      patch admin_maintenance_entity_domain_path(tenant.id, tenant_domain),
            params: { entity_domain: { name: tenant_domain.name, color: tenant_domain.color, page_skeleton_key: "forged" } },
            headers: { "Accept" => "application/json" }

      expect(response).to have_http_status(:forbidden)
      expect(tenant_domain.reload.page_skeleton_key).to be_blank
    end
  end
end
