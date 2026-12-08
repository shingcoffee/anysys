# frozen_string_literal: true

require "rails_helper"

RSpec.describe Operations::SetDomainSkeleton do
  let(:customer) { create(:customer) }
  let(:other) { create(:customer) }
  let(:admin) { create(:user, :admin, customer: customer) }
  let(:context) { Operations::Context.new(customer: customer, actor: admin, channel: "assistant") }
  let!(:domain) { create(:entity_domain, customer: customer, name: "Academics") }
  let!(:style) { create(:page_skeleton, key: "glassmorphism", name: "Glassmorphism", frame: "hero") }

  def run(payload = { "domain" => "Academics", "skeleton" => style.key }, ctx: context)
    Operations::Activities::Execute.call(operation: "set_domain_skeleton", input: payload, context: ctx)
  end

  it "sets the domain default to an active style" do
    outcome = run

    expect(outcome.status).to eq("succeeded"), Array(outcome.violations).map(&:as_json).inspect
    expect(domain.reload.page_skeleton_key).to eq("glassmorphism")
    expect(outcome.data).to eq("domain" => "Academics", "page_skeleton" => "glassmorphism")
    expect(outcome.effects).to eq([{ "kind" => "domain", "action" => "updated", "name" => "Academics" }])
  end

  it "clears the default when skeleton is none" do
    domain.update!(page_skeleton_key: style.key)

    outcome = run({ "domain" => "Academics", "skeleton" => "none" })

    expect(outcome.status).to eq("succeeded")
    expect(domain.reload.page_skeleton_key).to be_nil
  end

  it "reports a missing domain and a missing style" do
    missing_domain = run({ "domain" => "Unknown", "skeleton" => style.key })
    missing_style = run({ "domain" => "Academics", "skeleton" => "no_such_style" })

    expect(missing_domain.violations.map { |violation| [violation.code, violation.pointer] })
      .to eq([["entity_domain.not_found", "/domain"]])
    expect(missing_style.violations.map { |violation| [violation.code, violation.pointer] })
      .to eq([["page_skeleton.not_found", "/skeleton"]])
  end

  it "never uses another customer's domain" do
    create(:entity_domain, customer: other, name: "Academics")

    outcome = run({ "domain" => "Academics", "skeleton" => style.key })
    expect(outcome.status).to eq("succeeded")
    expect(EntityDomain.find_by_name(other.id, "Academics").page_skeleton_key).to be_nil
  end

  it "forbids a member and another customer's admin" do
    [create(:user, :member, customer: customer), create(:user, :admin, customer: other)].each do |actor|
      ctx = Operations::Context.new(customer: customer, actor: actor, channel: "assistant")
      expect(run(ctx: ctx).status).to eq("forbidden")
    end
    expect(domain.reload.page_skeleton_key).to be_nil
  end

  it "replays a stored outcome for the same idempotency key" do
    ctx = Operations::Context.new(customer: customer, actor: admin, channel: "assistant",
                                  idempotency_key: "set-domain-skeleton-1")
    run(ctx: ctx)

    expect(run(ctx: ctx).replayed).to be(true)
    expect(domain.reload.page_skeleton_key).to eq("glassmorphism")
  end

  it "returns a dry_run plan without writing" do
    outcome = run(ctx: Operations::Context.new(customer: customer, actor: admin, channel: "assistant", dry_run: true))

    expect(outcome.status).to eq("dry_run")
    expect(outcome.plan).to eq([{ "kind" => "domain", "action" => "updated", "name" => "Academics" }])
    expect(domain.reload.page_skeleton_key).to be_nil
  end
end
