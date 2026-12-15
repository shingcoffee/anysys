class AllowFreeTrialDefaultBillingPlan < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :billing_plans,
      "is_default = 0 OR (active = 1 AND archived_at IS NULL AND amount_usd = 0 AND amount_cny = 0 AND trial_days = 0)",
      name: "billing_plans_integrity_1"
    add_check_constraint :billing_plans,
      "is_default = 0 OR (active = 1 AND archived_at IS NULL AND amount_usd = 0 AND amount_cny = 0)",
      name: "billing_plans_integrity_1"
  end
end
