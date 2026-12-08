# frozen_string_literal: true

require "rails_helper"

# Public page surface uses the bare `page_skeleton` layout and
# PageSkeletons::FrameComponent. FrameComponent wraps output in an element
# with `data-page-skeleton="<resolved key>"` (minimal for a short single-field
# form). Same-page success sets flash[:page_submitted] so the designed success
# state renders instead of duplicating the notice in the old chrome.
RSpec.describe "Public page skeleton frame", type: :request do
  let_it_be(:customer) { create(:customer) }
  let(:entity) do
    create(:entity, customer: customer, property_schema: [
      { "name" => "Full Name", "name_slug" => "full_name", "type" => "String", "html_type" => "text" }
    ].to_json)
  end

  def launched_page(form_settings: {}, presentation: nil, **audiences)
    configuration = {
      form_settings: form_settings,
      metadata: { entity_id: entity.id, entity_name: entity.name },
      pages: [{ "id" => "page_1", "fields" => [
        { "id" => "f_full_name", "property_slug" => "full_name", "source" => "entity",
          "label" => "Full Name", "html_type" => "text" }
      ] }]
    }
    configuration[:presentation] = presentation if presentation
    Current.set(customer: customer) do
      create(:page, customer: customer, entity: entity, launched: true, **audiences,
                    configuration: configuration.to_json)
    end
  end

  def page_url(page)
    "/#{customer.id}/page/#{page.public_uuid}"
  end

  describe "GET show" do
    let!(:page_rec) { launched_page(audience_admin: false, audience_public: true) }

    it "renders the skeleton frame for a short public form" do
      get page_url(page_rec)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('data-page-skeleton="minimal"')
      expect(response.body).to include(CGI.escapeHTML(page_rec.name))
      expect(response.body).to include(CGI.escapeHTML(customer.name))
      expect(response.body).to include("Full Name")
      expect(response.body).to include("min-h-screen bg-white antialiased")
      expect(response.body).to include('name="robots" content="noindex"')
    end

    it "never names a field hidden from the public audience, nor promotes its heading" do
      entity.update!(property_schema: [
        { "name" => "Full Name", "name_slug" => "full_name", "type" => "String", "html_type" => "text" },
        { "name" => "Salary band", "name_slug" => "salary_band", "type" => "String", "html_type" => "text",
          "visibility" => { "admin" => true, "member" => false, "public" => false } }
      ].to_json)
      hidden = Current.set(customer: customer) do
        create(:page, customer: customer, entity: entity, launched: true, audience_admin: false, audience_public: true,
                      configuration: {
                        metadata: { entity_id: entity.id, entity_name: entity.name },
                        pages: [{ "id" => "page_1", "fields" => [
                          { "id" => "h1", "property_type" => "layout", "field_type" => "heading", "content" => "Internal band" },
                          { "id" => "f_salary", "property_slug" => "salary_band", "source" => "entity",
                            "label" => "Salary band", "html_type" => "text" },
                          { "id" => "f_full_name", "property_slug" => "full_name", "source" => "entity",
                            "label" => "Full Name", "html_type" => "text" }
                        ] }]
                      }.to_json)
      end

      get page_url(hidden)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Full Name")
      expect(response.body).not_to include("Salary band")
      expect(Nokogiri::HTML(response.body).css("h1").map(&:text).join).not_to include("Internal band")
    end

    it "keeps the empty-state copy when generated content is blank" do
      empty = Current.set(customer: customer) do
        create(:page, :public_only, customer: customer, launched: true)
      end

      get page_url(empty)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("public_views.public_pages.empty"))
      expect(response.body).to include("data-page-skeleton=")
    end
  end

  describe "same-page success" do
    it "sets flash[:page_submitted] and shows the success message once on return" do
      page_rec = launched_page(form_settings: { modes: ["create"], success_message: "Welcome, student!" },
                               audience_admin: false, audience_public: true)

      post page_url(page_rec), params: { entity: { full_name: "Grace" } }

      expect(response).to redirect_to(page_url(page_rec))
      expect(flash[:notice]).to eq("Welcome, student!")
      expect(flash[:page_submitted]).to eq(page_rec.id)

      follow_redirect!

      expect(response).to have_http_status(:ok)
      expect(response.body.scan("Welcome, student!").size).to eq(1)
    end
  end

  describe "refused submit" do
    it "does not set page_submitted and redisplays field errors" do
      page_rec = launched_page(form_settings: { modes: ["create"] }, audience_admin: false, audience_public: true)
      bind_page_flowchart(page_rec, body: <<~RUBY)
        return FlowchartRuntime::Step.fail_message(ctx, { "en" => "Pick another name" }, field: "full_name")
      RUBY

      expect do
        post page_url(page_rec), params: { entity: { full_name: "Grace" } }
      end.not_to change(EntityEntry, :count)

      expect(flash[:page_submitted]).to be_nil
      expect(URI(response.location).path).to eq(page_url(page_rec))
      follow_redirect!
      expect(response.body).to include("Pick another name")
      expect(response.body).to include('data-page-skeleton="minimal"')
    end
  end

  describe "captcha rejection" do
    it "re-renders the skeleton frame at 422" do
      page_rec = launched_page(audience_admin: false, audience_public: true)
      allow_any_instance_of(PublicPagesController).to receive(:submit) do |controller|
        controller.send(:handle_captcha_rejection, :invalid)
      end

      post page_url(page_rec), params: { entity: { full_name: "Grace" } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include('data-page-skeleton="minimal"')
      expect(response.body).to include("Full Name")
    end
  end

  describe "shared page presentation override" do
    let(:other_customer) { create(:customer) }

    it "shows the overriding customer's copy and the global default to everyone else" do
      shared = Current.set(customer: nil, shared_resources_mode: true) do
        create(:page, :shared, :for_public, launched: true, configuration: {
          form_settings: { modes: ["create"] },
          presentation: { skeleton: "classic", title: "Global library card", eyebrow: "Global eyebrow" },
          metadata: {},
          pages: [{ "id" => "page_1", "fields" => [] }]
        }.to_json)
      end
      global_head = shared.current_version_id

      Current.set(customer: customer, shared_resources_mode: false) do
        loaded = Page.find(shared.id)
        config = JSON.parse(loaded.configuration)
        config["presentation"] = {
          "skeleton" => "classic",
          "title" => "Harbor branch card",
          "eyebrow" => "Harbor eyebrow"
        }
        loaded.configuration = config.to_json
        loaded.save!
      end

      get "/#{customer.id}/page/#{shared.public_uuid}"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Harbor branch card")
      expect(response.body).to include("Harbor eyebrow")
      expect(response.body).not_to include("Global library card")
      expect(response.body).not_to include("Global eyebrow")

      get "/#{other_customer.id}/page/#{shared.public_uuid}"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Global library card")
      expect(response.body).to include("Global eyebrow")
      expect(response.body).not_to include("Harbor branch card")
      expect(response.body).not_to include("Harbor eyebrow")

      expect(shared.reload.current_version_id).to eq(global_head)
    end
  end

  describe "presentation HTML escaping" do
    it "renders an eyebrow and title containing a script tag as text" do
      page_rec = launched_page(
        presentation: {
          "skeleton" => "classic",
          "eyebrow" => "<script>alert('eyebrow-xss')</script>",
          "title" => "<script>alert('title-xss')</script>"
        },
        audience_admin: false, audience_public: true
      )

      get page_url(page_rec)

      expect(response).to have_http_status(:ok)
      html = Nokogiri::HTML(response.body)
      expect(html.at_css("h1").text).to include("<script>alert('title-xss')</script>")
      expect(html.text).to include("<script>alert('eyebrow-xss')</script>")
      expect(response.body).not_to include("<script>alert('eyebrow-xss')</script>")
      expect(response.body).not_to include("<script>alert('title-xss')</script>")
    end
  end

  describe "zh-CN skeleton chrome" do
    it "renders the purpose submit label and form heading in Chinese" do
      page_rec = launched_page(audience_admin: false, audience_public: true, presentation: { skeleton: "spotlight" })

      get page_url(page_rec), params: { locale: "zh-CN" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('lang="zh-CN"')
      expect(response.body).to include(I18n.t("page_skeletons.actions.create", locale: :"zh-CN"))
      expect(response.body).to include(I18n.t("comp_page_skeletons.form.heading.create", locale: :"zh-CN"))
      expect(response.body).not_to include(I18n.t("comp_page_skeletons.form.heading.create", locale: :en))
    end
  end
end
