# frozen_string_literal: true

require "rails_helper"

RSpec.describe Platform::Customers::ProfileComponent, type: :component do
  let(:customer) do
    build_stubbed(
      :customer,
      id: 39972103,
      name: "Northwind Traders",
      alias: "Northwind",
      contact: "Ada Lovelace",
      phone: "+1 555 0100",
      address: "1 Harbor Street\nLondon",
      industry: :technology,
      tier: :enterprise,
      locale: "zh-CN",
      domain: "northwind.example",
      status: :active,
      created_at: Time.zone.parse("2026-03-01 09:00"),
      updated_at: Time.zone.parse("2026-04-02 15:30")
    )
  end

  let(:founder) do
    build_stubbed(:user, email: "ada@northwind.example", first_name: "Ada", last_name: "Lovelace",
                         created_at: Time.zone.parse("2026-03-01 09:00"), confirmed_at: Time.zone.parse("2026-03-01 09:05"),
                         last_sign_in_at: 3.hours.ago, sign_in_count: 12)
  end

  let(:feature_module) { build_stubbed(:feature_module, key: "email", name: "Email") }
  let(:subscription) do
    build_stubbed(:billing_subscription, status: "trialing", amount_cents: 0, currency: "USD", interval: "monthly",
                                         trial_end: Time.zone.parse("2026-12-23"), current_period_end: Time.zone.parse("2026-12-23"),
                                         plan: build_stubbed(:billing_plan, name: "Free"), plan_snapshot: { "name" => "Free" })
  end

  def overview(**overrides)
    Customers::Overview::Result.new(
      founder: founder, user_count: 3, role_counts: { "admin" => 1, "member" => 2 },
      last_sign_in_at: 3.hours.ago, administrators: [founder], administrator_count: 1,
      subscription: subscription, enabled_modules: [feature_module], record_count: 1250,
      **overrides
    )
  end

  def component(record = customer, **overrides)
    described_class.new(customer: record, overview: overview(**overrides), platform_customer_id: 81721200)
  end

  def render_profile(record = customer, **overrides)
    render_inline(component(record, **overrides))
  end

  it "groups identity, contact, and account without a role" do
    render_profile

    expect(page).to have_css("h2", text: "Organization")
    expect(page).to have_css("h2", text: "Primary contact")
    expect(page).to have_css("h2", text: "Account")
    expect(page).to have_text("Northwind Traders")
    expect(page).to have_text("northwind.example")
    expect(page).to have_text("Northwind")
    expect(page).to have_text("Technology")
    expect(page).to have_text("简体中文")
    expect(page).to have_link("+1 555 0100", href: "tel:+15550100")
    expect(page).to have_text("1 Harbor Street")
    expect(page).to have_text("39972103")
    expect(page).to have_text("Enterprise")
    expect(page).to have_text("Active")
    expect(page).to have_no_text("Role")
    expect(page).to have_no_css("[role='status']")
  end

  it "leads with the sign-up account and its activity" do
    render_profile

    signup = page.find("section[aria-labelledby='customer-signup-title']")
    expect(signup).to have_css("h2", text: "Sign-up")
    expect(signup).to have_link("ada@northwind.example", href: "mailto:ada@northwind.example")
    expect(signup).to have_text("Ada Lovelace")
    expect(signup).to have_text("Confirmed")
    expect(signup).to have_text("about 3 hours ago")
    expect(signup).to have_text("12")
    expect(component.header_description).to eq("Signed up with ada@northwind.example")
  end

  it "flags an unconfirmed sign-up that never signed in" do
    founder.confirmed_at = nil
    founder.last_sign_in_at = nil
    render_profile

    signup = page.find("section[aria-labelledby='customer-signup-title']")
    expect(signup).to have_text("Unconfirmed")
    expect(signup).to have_text("Never")
  end

  it "summarizes usage" do
    render_profile

    stats = page.find("section[aria-label='Usage summary']")
    expect(stats).to have_text("3")
    expect(stats).to have_text("1 admin · 2 members")
    expect(stats).to have_text("1,250")
    expect(stats).to have_text("about 3 hours ago")
  end

  it "lists administrators and how many are not shown" do
    render_profile(administrator_count: 7)

    team = page.find("section[aria-labelledby='customer-team-title']")
    expect(team).to have_link("ada@northwind.example", href: "mailto:ada@northwind.example")
    expect(team).to have_text("+6 more administrators")
  end

  it "shows the subscription with a link to the billing record" do
    render_profile

    billing = page.find("section[aria-labelledby='customer-subscription-title']")
    expect(billing).to have_text("Free")
    expect(billing).to have_text("Trialing")
    expect(billing).to have_text("Trial ends")
    expect(billing).to have_link("View subscription", href: "/81721200/admin/maintenance/platform/billing/subscriptions/#{subscription.id}")
  end

  it "lists enabled modules" do
    render_profile

    expect(page.find("section[aria-labelledby='customer-modules-title']")).to have_css("li", text: feature_module.display_name)
  end

  it "explains empty sign-up, team, billing, and modules" do
    render_profile(founder: nil, user_count: 0, role_counts: {}, last_sign_in_at: nil, administrators: [],
                   administrator_count: 0, subscription: nil, enabled_modules: [], record_count: 0)

    expect(page).to have_text("No user account has been created for this organization yet.")
    expect(page).to have_text("This organization has no administrators.")
    expect(page).to have_text("No subscription yet.")
    expect(page).to have_text("No modules are enabled.")
    expect(page).to have_text("0 admins · 0 members")
    expect(component(founder: nil).header_description).to be_nil
  end

  it "labels blank optional fields and an unset language" do
    customer.alias = nil
    customer.contact = ""
    customer.phone = nil
    customer.address = nil
    customer.locale = nil
    customer.domain = nil
    render_profile

    expect(page).to have_text("Not set", count: 5)
    expect(page).to have_text("Follows the browser")
    expect(page).to have_no_link(href: /^tel:/)
  end

  it "explains an inactive account that can be restored" do
    customer.status = :inactive
    profile = component

    expect(profile).to be_in_trash
    expect(profile).not_to be_active
    expect(profile.header_badges).to include(hash_including(label: "Inactive", variant: :default))

    render_inline(profile)
    expect(page).to have_css("[role='status']", text: "This organization is in the trash")
    expect(page).to have_text("Inactive")
  end

  it "escapes the organization name" do
    customer.name = "Acme <script>alert(1)</script>"
    render_profile
    expect(page).to have_text("Acme <script>alert(1)</script>")
    expect(page).to have_no_css("script")
  end

  it "translates the profile in zh-CN" do
    I18n.with_locale(:"zh-CN") { render_profile }

    expect(page).to have_css("h2", text: "组织资料")
    expect(page).to have_css("h2", text: "主要联系人")
    expect(page).to have_css("h2", text: "账户")
    expect(page).to have_css("h2", text: "注册信息")
    expect(page).to have_css("h2", text: "管理员")
    expect(page).to have_css("h2", text: "订阅")
    expect(page).to have_css("h2", text: "已启用模块")
    expect(page).to have_text("1 名管理员 · 2 名成员")
    expect(page).to have_text("简体中文")
    expect(page).to have_no_text("Translation missing")
  end
end
