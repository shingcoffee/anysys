class AddMemberAndAgreementCodeToPaymentSubscriptions < ActiveRecord::Migration[8.1]
  def change
    add_column :payment_subscriptions, :user_id, :integer
    add_column :payment_subscriptions, :agreement_code, :string
    add_index :payment_subscriptions, %i[customer_id user_id]
    add_index :payment_subscriptions, %i[provider agreement_code], unique: true,
              where: "agreement_code IS NOT NULL"
  end
end
