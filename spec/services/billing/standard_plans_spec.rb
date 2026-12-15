# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::StandardPlans do
  before do
    Billing::PlanLimit.delete_all
    Billing::Plan.delete_all
    Billing::CountableItem.delete_all
  end

  describe ".seed!" do
    it "creates exactly 4 plans" do
      described_class.seed!
      expect(Billing::Plan.count).to eq(4)
    end

    it "creates plans with the expected codes" do
      described_class.seed!
      codes = Billing::Plan.pluck(:code)
      expect(codes).to contain_exactly(
        "free", "starter-monthly", "pro-monthly", "enterprise-monthly"
      )
    end

    it "sets dual USD prices correctly" do
      described_class.seed!
      expect(Billing::Plan.find_by!(code: "free").amount_usd).to eq(0.00)
      expect(Billing::Plan.find_by!(code: "starter-monthly").amount_usd).to eq(29.00)
      expect(Billing::Plan.find_by!(code: "pro-monthly").amount_usd).to eq(99.00)
      expect(Billing::Plan.find_by!(code: "enterprise-monthly").amount_usd).to eq(499.00)
    end

    it "sets dual CNY prices correctly" do
      described_class.seed!
      expect(Billing::Plan.find_by!(code: "free").amount_cny).to eq(0.00)
      expect(Billing::Plan.find_by!(code: "starter-monthly").amount_cny).to eq(299.00)
      expect(Billing::Plan.find_by!(code: "pro-monthly").amount_cny).to eq(999.00)
      expect(Billing::Plan.find_by!(code: "enterprise-monthly").amount_cny).to eq(4999.00)
    end

    it "marks exactly one plan as default" do
      described_class.seed!
      expect(Billing::Plan.where(is_default: true).count).to eq(1)
    end

    it "marks the free plan as the default" do
      described_class.seed!
      expect(Billing::Plan.find_by!(code: "free").is_default).to be true
    end

    it "creates PlanLimit rows for the free plan" do
      described_class.seed!
      free_plan = Billing::Plan.find_by!(code: "free")
      expect(free_plan.limit_for("user")).to eq(3)
      expect(free_plan.limit_for("domain")).to eq(2)
      expect(free_plan.limit_for("member")).to eq(1)
      expect(free_plan.limit_for("email")).to eq(500)
      expect(free_plan.limit_for("ai_conversation")).to eq(20)
    end

    it "caps every registered countable item on every plan" do
      described_class.seed!
      Billing::Plan.all.each do |plan|
        expect(plan.plan_limits.map(&:item_key)).to match_array(Billing::Countable::Registry.keys)
      end
    end

    it "creates PlanLimit rows for the pro-monthly plan" do
      described_class.seed!
      pro = Billing::Plan.find_by!(code: "pro-monthly")
      expect(pro.limit_for("domain")).to eq(50)
      expect(pro.limit_for("website_page")).to eq(200)
      expect(pro.limit_for("member")).to eq(25)
    end

    it "keeps the home-site page and entity figures out of plan limits" do
      described_class.seed!
      expect(Billing::PlanLimit.where(item_key: %w[page entity])).to be_empty
      expect(described_class::CATALOG.first.fetch(:limits)).to include("page" => 10, "entity" => 5)
      expect(described_class.starter_limits.keys).to eq(Billing::Countable::Registry.keys)
    end

    it "sets unlimited (-1) limits for the enterprise plan" do
      described_class.seed!
      enterprise = Billing::Plan.find_by!(code: "enterprise-monthly")
      expect(enterprise.limit_for("domain")).to eq(Billing::PlanLimit::UNLIMITED)
      expect(enterprise.limit_for("member")).to eq(Billing::PlanLimit::UNLIMITED)
    end

    it "enables all registered countable items (and no longer flowchart)" do
      described_class.seed!
      enabled_keys = Billing::CountableItem.enabled.pluck(:key)
      expect(enabled_keys).to match_array(Billing::Countable::Registry.keys)
      expect(enabled_keys).to contain_exactly("user", "member", "domain", "website_page", "ai_conversation",
                                              "email", "sms", "payment")
      expect(enabled_keys).not_to include("flowchart")
    end

    it "creates paid plans without a trial" do
      described_class.seed!
      expect(Billing::Plan.where.not(code: "free").pluck(:trial_days).uniq).to eq([0])
    end

    it "creates the default free plan as a 7-day free trial" do
      described_class.seed!
      expect(Billing::Plan.find_by!(code: "free")).to have_attributes(trial_days: 7, is_default: true, free_trial?: true)
    end

    context "idempotency" do
      it "running twice still yields 4 plans (no duplicates)" do
        described_class.seed!
        described_class.seed!
        expect(Billing::Plan.count).to eq(4)
      end

      it "running twice produces no duplicate plan_limits" do
        described_class.seed!
        described_class.seed!
        Billing::Plan.all.each do |plan|
          expect(plan.plan_limits.count).to eq(Billing::Countable::Registry.keys.size)
        end
      end

      it "does not create duplicate countable items" do
        described_class.seed!
        described_class.seed!
        keys = Billing::CountableItem.pluck(:key)
        expect(keys.uniq.length).to eq(keys.length)
      end
    end

    context "with an existing plan whose name has been edited" do
      it "preserves explicit catalog edits on re-seed" do
        described_class.seed!
        # The seeder always updates attributes on subsequent runs — this is the
        # intended convergence behaviour (unlike the old find_and_skip approach).
        free_plan = Billing::Plan.find_by!(code: "free")
        free_plan.update_column(:name, "Custom Free Tier")

        described_class.seed!
        expect(free_plan.reload.name).to eq("Custom Free Tier")
      end
    end

    context "when no default plan exists before seeding" do
      it "marks only the free plan as default" do
        described_class.seed!
        expect(Billing::Plan.where(is_default: true).pluck(:code)).to eq(["free"])
      end
    end
  end
end
