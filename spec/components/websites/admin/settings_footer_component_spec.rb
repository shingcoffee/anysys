# frozen_string_literal: true

require "rails_helper"

RSpec.describe Websites::Admin::SettingsFooterComponent, type: :component do
  let(:website) do
    build_stubbed(
      :website,
      footer: {
        "blurb" => "Visit us downtown.",
        "columns" => [{ "heading" => "Visit", "links" => [{ "label" => "Home", "url" => "/" }] }]
      }
    )
  end

  it "renders the blurb, columns editor, and add-column slot" do
    render_inline(
      Websites::Admin::SettingsFormComponent.new(
        website: website,
        customer_id: "81721200",
        form_url: "/81721200/admin/settings/modules/website/site"
      )
    )

    expect(page).to have_css("#website-settings-panel-footer #website-settings-footer", visible: :all)
    expect(page).to have_field("website[footer][blurb]", with: "Visit us downtown.", visible: :all)
    expect(page).to have_css("ol[data-footer-columns][data-controller='countable-items-reorder']", visible: :all)
    expect(page).to have_css("[data-footer-add-column='true']", visible: :all)
    expect(page).to have_css("#website-settings-footer-columns", visible: :all)
  end
end
