# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Admin::AuthorizationActionComponent, type: :component do
  def render_action(action, **options)
    render_inline described_class.new(action: action, provider: "paypal", confirmation_url: "/confirm",
                                      result_url: "https://example.test/checkout", submit_label: "Continue", **options)
  end

  it "links to the provider's approval page" do
    render_action({ kind: :redirect, url: "https://www.paypal.com/approve" }, hint: "Approve at PayPal")
    expect(page).to have_text("Approve at PayPal")
    expect(page).to have_link("Continue", href: "https://www.paypal.com/approve")
  end

  it "posts the signed provider form without a Rails CSRF token" do
    render_action({ kind: :provider_form, action_url: "https://openapi.alipay.com/gateway.do",
                    fields: { "sign" => "signed", "biz_content" => "<script>x</script>" } })
    expect(page).to have_css('form[action="https://openapi.alipay.com/gateway.do"][data-turbo="false"]')
    expect(page).to have_css('input[name="sign"][value="signed"]', visible: :all)
    expect(page).not_to have_css('input[name="authenticity_token"], script', visible: :all)
  end

  it "confirms a Stripe SetupIntent with the card form" do
    render_action({ kind: :stripe_setup, publishable_key: "pk_test", client_secret: "seti_secret" })
    mount = page.find('[data-controller="payments--stripe-card"]')
    expect(mount["data-payments--stripe-card-billing-setup-value"]).to eq("true")
    expect(mount["data-payments--stripe-card-setup-client-secret-value"]).to eq("seti_secret")
    expect(mount["data-payments--stripe-card-confirmation-url-value"]).to eq("/confirm")
    expect(mount["data-payments--stripe-card-result-url-value"]).to eq("https://example.test/checkout")
    expect(mount["data-payments--stripe-card-client-secret-value"]).to be_nil
    expect(page).to have_button("Continue")
  end

  it "renders nothing for an unknown step or a Stripe setup without a publishable key" do
    render_action({ kind: :stripe_setup, client_secret: "seti_secret" })
    expect(page).not_to have_css("[data-authorization-action]")
    render_action(nil)
    expect(page).not_to have_css("[data-authorization-action]")
  end
end
