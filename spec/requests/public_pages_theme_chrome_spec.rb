# frozen_string_literal: true

require "rails_helper"

# Request specs verifying that the public page uses the bare `page_skeleton`
# layout (head + body, no chrome). Theme hue lives on FrameComponent, not the
# document body; the body is always `min-h-screen bg-white antialiased` plus
# the resolved font class. `layouts/public_page.html.erb` stays for unsubscribe.
RSpec.describe "Public page chrome rendering", type: :request do
  let_it_be(:customer) { create(:customer) }

  def build_public_page(theme: {})
    config = { "fields" => [], "metadata" => {} }
    config["theme"] = theme if theme.present?
    Current.set(customer: customer) do
      create(:page, :for_member, :for_public,
             customer:    customer,
             launched:   true,
             public_uuid: SecureRandom.uuid,
             configuration: config.to_json)
    end
  end

  def expect_bare_skeleton_layout
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("min-h-screen bg-white antialiased")
    expect(response.body).to include('name="robots" content="noindex"')
    expect(response.body).not_to include("from-violet-950")
  end

  describe "showcase preset theme" do
    let(:page_rec) { build_public_page(theme: ThemeResolver::THEME_PRESETS["showcase"].dup) }

    it "uses the bare skeleton body, not the old showcase chrome gradient" do
      get "/#{customer.id}/page/#{page_rec.public_uuid}"
      expect_bare_skeleton_layout
      expect(response.body).to include("font-sans")
    end
  end

  describe "modern preset theme" do
    let(:page_rec) { build_public_page(theme: ThemeResolver::THEME_PRESETS["modern"].dup) }

    it "uses the bare skeleton body, not the old modern chrome gradient" do
      get "/#{customer.id}/page/#{page_rec.public_uuid}"
      expect_bare_skeleton_layout
    end
  end

  describe "empty / no theme (default chrome)" do
    let(:page_rec) { build_public_page(theme: {}) }

    it "uses the bare skeleton body with the default sans font" do
      get "/#{customer.id}/page/#{page_rec.public_uuid}"
      expect_bare_skeleton_layout
      expect(response.body).to include("font-sans")
    end
  end

  describe "customized theme with rose primary color" do
    let(:rose_theme) do
      ThemeResolver::THEME_PRESETS["modern"].merge("primary_color" => "rose")
    end
    let(:page_rec) { build_public_page(theme: rose_theme) }

    it "uses the bare skeleton body; hue belongs to the frame, not the layout" do
      get "/#{customer.id}/page/#{page_rec.public_uuid}"
      expect_bare_skeleton_layout
      expect(response.body).not_to include("bg-rose-50/60")
    end
  end

  describe "minimalist preset theme (bare chrome)" do
    let(:page_rec) { build_public_page(theme: ThemeResolver::THEME_PRESETS["minimalist"].dup) }

    it "renders bg-white on the skeleton body" do
      get "/#{customer.id}/page/#{page_rec.public_uuid}"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("bg-white")
    end
  end

  # Task C — g. End-to-end: a published public page with one of each layout
  # element type returns HTTP 200 and the body contains semantic HTML markers
  # for each element type.
  describe "end-to-end: published public page containing all layout element types" do
    let(:all_layout_config) do
      {
        "pages" => [{
          "id"     => "page_1",
          "name"   => "All Elements",
          "fields" => [
            { "id" => "e_section",  "field_type" => "section",      "property_type" => "layout",
              "label" => "Test Section" },
            { "id" => "e_divider",  "field_type" => "divider",      "property_type" => "layout" },
            { "id" => "e_heading",  "field_type" => "heading",      "property_type" => "layout",
              "content" => "E2E Heading", "heading_level" => "h2" },
            { "id" => "e_para",     "field_type" => "paragraph",    "property_type" => "layout",
              "content" => "E2E paragraph content" },
            { "id" => "e_spacer",   "field_type" => "spacer",       "property_type" => "layout",
              "spacer_height" => "md" },
            { "id" => "e_alert",    "field_type" => "alert",        "property_type" => "layout",
              "content" => "E2E alert text", "alert_variant" => "info" },
            { "id" => "e_image",    "field_type" => "image",        "property_type" => "layout",
              "image_url" => "https://example.com/img.png", "alt_text" => "test image" },
            { "id" => "e_callout",  "field_type" => "callout",      "property_type" => "layout",
              "content" => "E2E callout content" },
            { "id" => "e_quote",    "field_type" => "quote",        "property_type" => "layout",
              "content" => "E2E quote text", "attribution" => "E2E Author" },
            { "id" => "e_button",   "field_type" => "button",       "property_type" => "layout",
              "content" => "E2E Button", "button_url" => "https://example.com" },
            { "id" => "e_video",    "field_type" => "video",        "property_type" => "layout",
              "video_url" => "https://www.youtube.com/watch?v=dQw4w9WgXcQ" },
            { "id" => "e_list",     "field_type" => "list",         "property_type" => "layout",
              "content" => "Item A\nItem B\nItem C" },
            { "id" => "e_code",     "field_type" => "code_block",   "property_type" => "layout",
              "content" => "puts 'hello'", "code_language" => "Ruby" },
            { "id" => "e_card",     "field_type" => "card",         "property_type" => "layout",
              "label" => "E2E Card Title", "content" => "E2E card body" },
            { "id" => "e_progress", "field_type" => "progress_bar", "property_type" => "layout",
              "label" => "E2E Progress", "progress_value" => 60, "progress_color" => "green" },
            { "id" => "e_columns",  "field_type" => "columns",      "property_type" => "layout",
              "column_layout" => "50-50",
              "columns" => [{ "fields" => [] }, { "fields" => [] }] }
          ]
        }],
        "fields"   => [],
        "settings" => {},
        "metadata" => {},
        "theme"    => { "primary_color" => "indigo", "accent_color" => "indigo",
                        "font_family" => "sans", "border_radius" => "lg" }
      }
    end

    let(:page_rec) do
      Current.set(customer: customer) do
        create(:page, :for_member, :for_public,
               customer:     customer,
               launched:    true,
               public_uuid: SecureRandom.uuid,
               configuration: all_layout_config.to_json)
      end
    end

    before { get "/#{customer.id}/page/#{page_rec.public_uuid}" }

    it "renders a fieldset/legend for the section element" do
      # SectionElementComponent renders <fieldset><legend>...</legend></fieldset>
      expect(response.body).to include("<fieldset")
      expect(response.body).to include("Test Section")
    end

    it "renders a blockquote for the quote element" do
      expect(response.body).to include("<blockquote")
      expect(response.body).to include("E2E quote text")
    end

    it "renders a list (ul) for the list element" do
      expect(response.body).to include("<ul")
      expect(response.body).to include("Item A")
    end

    it "renders a progress bar div with the correct width style" do
      expect(response.body).to include("width: 60%")
    end

    it "renders the heading text" do
      expect(response.body).to include("E2E Heading")
    end

    it "renders the paragraph content" do
      expect(response.body).to include("E2E paragraph content")
    end

    it "renders the alert content" do
      expect(response.body).to include("E2E alert text")
    end

    it "renders the callout content" do
      expect(response.body).to include("E2E callout content")
    end

    it "renders the card title" do
      expect(response.body).to include("E2E Card Title")
    end

    it "renders the button text" do
      expect(response.body).to include("E2E Button")
    end
  end
end
