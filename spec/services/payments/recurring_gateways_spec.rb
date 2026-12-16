require "rails_helper"

RSpec.describe Payments::RecurringGateways do
  let_it_be(:customer) { create(:customer) }

  def configured_account(provider)
    a = Payments::MerchantAccount.unscoped_by_tenant.create!(
      customer_id: customer.id, provider: provider, mode: "sandbox",
      merchant_id: "M-#{provider}", status: "active"
    )
    Payments::Gateways.for(provider).credential_fields.each { |f| a.write_credentials(f[:name] => "v") }
    a.save!
    a
  end

  before { Current.customer = customer }

  it "excludes a recurring gateway that has no member_recurring_flow" do
    expect(Payments::Gateways::Alipay.member_recurring_flow).to be_nil
    expect(Payments::Gateways::Alipay.capabilities).to include(:recurring)
  end

  it "returns member-flow gateways that are eligible, recurring, and recurring_ready" do
    Payments::PlatformGateway.for_provider("stripe").update!(available: true)
    Payments::PlatformGateway.for_provider("alipay").update!(available: true)
    Payments::PlatformGateway.for_provider("paypal").update!(available: true)
    configured_account("stripe")
    configured_account("alipay")
    configured_account("paypal")
    allow(Payments::Gateways::Paypal).to receive(:capabilities).and_return(%i[one_time refunds webhooks])

    keys = described_class.for(customer).map(&:key)
    expect(keys).to include("stripe")
    expect(keys).not_to include("alipay")
    expect(keys).not_to include("paypal")
  end

  it "includes paypal when it declares :recurring and the account is ready" do
    Payments::PlatformGateway.for_provider("paypal").update!(available: true)
    configured_account("paypal")
    allow(Payments::Gateways::Paypal).to receive(:capabilities)
      .and_return(%i[one_time recurring refunds webhooks])

    expect(described_class.for(customer).map(&:key)).to include("paypal")
  end

  it "skips a member-flow gateway whose credentials cannot be resolved" do
    Payments::PlatformGateway.for_provider("stripe").update!(available: true)
    configured_account("stripe")
    allow(Payments::CredentialResolver).to receive(:call).and_call_original
    allow(Payments::CredentialResolver).to receive(:call)
      .with(customer: customer, provider: "stripe")
      .and_raise(Payments::Errors::CredentialsMissing, "missing")

    expect(described_class.for(customer).map(&:key)).not_to include("stripe")
  end

  it "skips a gateway whose account is not recurring_ready?" do
    Payments::PlatformGateway.for_provider("stripe").update!(available: true)
    configured_account("stripe")
    allow(Payments::Gateways::Stripe).to receive(:recurring_ready?).and_return(false)

    expect(described_class.for(customer).map(&:key)).not_to include("stripe")
  end

  it "forwards the currency filter to EligibleGateways" do
    Payments::PlatformGateway.for_provider("stripe").update!(available: true)
    configured_account("stripe")

    expect(described_class.for(customer, currency: "USD").map(&:key)).to include("stripe")
    expect(described_class.for(customer, currency: "CNY").map(&:key)).to include("stripe")
  end
end
