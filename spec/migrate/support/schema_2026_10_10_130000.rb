# Predecessor schema at version 2026_10_10_130000 for the migration-boundary
# specs, limited to the tables they load. Rebuilt by replaying db/migrate up to
# 20261010130000; do not regenerate from db/schema.rb.
ActiveRecord::Schema[8.1].define(version: 2026_10_10_130000) do
  create_table "billing_countable_items", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.boolean "enabled", default: false, null: false
    t.string "key", null: false
    t.string "label", null: false
    t.string "period", default: "total", null: false
    t.integer "position", default: 0, null: false
    t.string "unit"
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_billing_countable_items_on_key", unique: true
  end

  create_table "billing_coupons", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.integer "amount_off_cents"
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.string "currency"
    t.string "discount_type", null: false
    t.string "duration", null: false
    t.integer "duration_in_cycles"
    t.integer "max_redemptions"
    t.string "name", null: false
    t.integer "percent_off"
    t.datetime "redeem_by"
    t.integer "times_redeemed", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["active"], name: "index_billing_coupons_on_active"
    t.index ["code"], name: "index_billing_coupons_on_code", unique: true
  end

  create_table "billing_invoice_line_items", force: :cascade do |t|
    t.integer "amount_cents", null: false
    t.bigint "billing_invoice_id", null: false
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.string "description", null: false
    t.string "kind", null: false
    t.integer "quantity", default: 1, null: false
    t.integer "unit_amount_cents", null: false
    t.datetime "updated_at", null: false
    t.index ["billing_invoice_id"], name: "index_billing_invoice_line_items_on_billing_invoice_id"
    t.index ["customer_id"], name: "index_billing_invoice_line_items_on_customer_id"
  end

  create_table "billing_invoices", force: :cascade do |t|
    t.integer "attempt_count", default: 0, null: false
    t.bigint "billing_coupon_id"
    t.bigint "billing_subscription_id", null: false
    t.string "collection_mode"
    t.datetime "created_at", null: false
    t.string "currency"
    t.bigint "customer_id", null: false
    t.integer "discount_cents", default: 0, null: false
    t.datetime "due_at"
    t.datetime "issued_at"
    t.datetime "next_attempt_at"
    t.string "number"
    t.datetime "paid_at"
    t.bigint "payment_id"
    t.datetime "period_end"
    t.datetime "period_start"
    t.string "status", default: "draft", null: false
    t.integer "subtotal_cents", default: 0, null: false
    t.integer "tax_cents", default: 0, null: false
    t.integer "total_cents", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["billing_subscription_id"], name: "index_billing_invoices_on_billing_subscription_id"
    t.index ["customer_id"], name: "index_billing_invoices_on_customer_id"
    t.index ["number"], name: "index_billing_invoices_on_number", unique: true
    t.index ["status", "next_attempt_at"], name: "index_billing_invoices_on_status_and_next_attempt_at"
  end

  create_table "billing_payment_methods", force: :cascade do |t|
    t.datetime "authorized_at"
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.string "display_label"
    t.boolean "is_default", default: false, null: false
    t.bigint "payments_subscription_id"
    t.string "provider", null: false
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_billing_payment_methods_on_customer_id"
    t.index ["customer_id"], name: "index_billing_payment_methods_on_customer_id_active_default", unique: true, where: "is_default = TRUE AND status = 'active'"
    t.index ["payments_subscription_id"], name: "index_billing_payment_methods_on_payments_subscription_id"
  end

  create_table "billing_plan_limits", force: :cascade do |t|
    t.integer "billing_plan_id", null: false
    t.datetime "created_at", null: false
    t.string "item_key", null: false
    t.integer "limit_value", default: -1, null: false
    t.datetime "updated_at", null: false
    t.index ["billing_plan_id", "item_key"], name: "index_billing_plan_limits_on_billing_plan_id_and_item_key", unique: true
    t.index ["billing_plan_id"], name: "index_billing_plan_limits_on_billing_plan_id"
  end

  create_table "billing_plans", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.decimal "amount_cny", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "amount_usd", precision: 12, scale: 2, default: "0.0", null: false
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.text "description"
    t.string "interval", null: false
    t.boolean "is_default", default: false, null: false
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.integer "trial_days", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["active"], name: "index_billing_plans_on_active"
    t.index ["code"], name: "index_billing_plans_on_code", unique: true
    t.index ["position"], name: "index_billing_plans_on_position"
  end

  create_table "billing_settings", force: :cascade do |t|
    t.string "collection_mode", default: "manual", null: false
    t.datetime "created_at", null: false
    t.json "dunning_schedule"
    t.string "gateway_provider"
    t.integer "grace_period_days", default: 7, null: false
    t.integer "singleton_guard", default: 0, null: false
    t.integer "tax_rate_bps", default: 0, null: false
    t.integer "trial_ending_notice_days", default: 3, null: false
    t.datetime "updated_at", null: false
    t.index ["singleton_guard"], name: "index_billing_settings_singleton", unique: true
  end

  create_table "billing_subscriptions", force: :cascade do |t|
    t.integer "amount_cents", null: false
    t.bigint "billing_coupon_id"
    t.bigint "billing_plan_id", null: false
    t.boolean "cancel_at_period_end", default: false, null: false
    t.datetime "cancelled_at"
    t.datetime "created_at", null: false
    t.string "currency", default: "USD", null: false
    t.datetime "current_period_end"
    t.datetime "current_period_start"
    t.bigint "customer_id", null: false
    t.datetime "ended_at"
    t.string "interval", null: false
    t.datetime "past_due_at"
    t.bigint "payments_subscription_id"
    t.datetime "started_at"
    t.string "status", null: false
    t.datetime "trial_end"
    t.datetime "updated_at", null: false
    t.index ["billing_coupon_id"], name: "index_billing_subscriptions_on_billing_coupon_id"
    t.index ["billing_plan_id"], name: "index_billing_subscriptions_on_billing_plan_id"
    t.index ["customer_id"], name: "index_billing_subscriptions_on_customer_id"
    t.index ["customer_id"], name: "index_billing_subscriptions_on_customer_id_live_unique", unique: true, where: "status IN ('trialing','active','past_due','paused')"
    t.index ["payments_subscription_id"], name: "index_billing_subscriptions_on_payments_subscription_id"
    t.index ["status"], name: "index_billing_subscriptions_on_status"
  end

  create_table "customers", force: :cascade do |t|
    t.text "address"
    t.string "alias"
    t.string "contact"
    t.datetime "created_at", null: false
    t.string "domain", limit: 253
    t.integer "industry"
    t.string "locale"
    t.string "name", null: false
    t.string "phone"
    t.integer "role", default: 0, null: false
    t.integer "status", default: 0, null: false
    t.integer "tier", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_customers_on_created_at"
    t.index ["domain"], name: "index_customers_on_domain", unique: true
    t.index ["industry"], name: "index_customers_on_industry"
    t.index ["name"], name: "index_customers_on_name"
    t.index ["status"], name: "index_customers_on_status"
    t.index ["tier"], name: "index_customers_on_tier"
  end

  create_table "email_credentials", force: :cascade do |t|
    t.string "authentication", default: "plain", null: false
    t.json "config", default: {}, null: false
    t.datetime "created_at", null: false
    t.string "dkim_domain"
    t.boolean "dkim_enabled", default: false, null: false
    t.text "dkim_private_key"
    t.string "dkim_selector"
    t.string "domain"
    t.boolean "enable_starttls", default: true, null: false
    t.string "host"
    t.string "mode", null: false
    t.text "password", null: false
    t.integer "port", default: 587, null: false
    t.string "provider", default: "smtp", null: false
    t.boolean "ssl", default: false, null: false
    t.string "status", default: "active", null: false
    t.datetime "updated_at", null: false
    t.string "username"
    t.text "webhook_secret"
    t.index ["provider", "mode"], name: "index_email_credentials_on_provider_mode", unique: true
  end

  create_table "email_messages", force: :cascade do |t|
    t.string "bcc"
    t.text "body_html", null: false
    t.text "body_text"
    t.string "cc"
    t.datetime "created_at", null: false
    t.integer "customer_id", null: false
    t.datetime "delivered_at"
    t.integer "email_send_activity_id"
    t.integer "email_template_id"
    t.string "failure_code"
    t.string "failure_message"
    t.string "from", null: false
    t.string "idempotency_key"
    t.string "message_type", default: "transactional", null: false
    t.json "metadata", default: {}, null: false
    t.string "provider"
    t.string "provider_message_id"
    t.string "reply_to"
    t.datetime "sent_at"
    t.string "status", default: "pending", null: false
    t.string "subject", null: false
    t.string "to", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "created_at"], name: "index_email_messages_on_customer_id_and_created_at"
    t.index ["customer_id", "idempotency_key"], name: "idx_email_messages_customer_idem", unique: true, where: "idempotency_key IS NOT NULL"
    t.index ["customer_id", "status"], name: "index_email_messages_on_customer_id_and_status"
    t.index ["email_send_activity_id", "created_at"], name: "index_email_messages_on_email_send_activity_id_and_created_at"
    t.index ["email_template_id"], name: "index_email_messages_on_email_template_id"
    t.index ["provider_message_id"], name: "index_email_messages_on_provider_message_id"
  end

  create_table "email_send_activities", force: :cascade do |t|
    t.datetime "claimed_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.integer "customer_id", null: false
    t.integer "email_template_id"
    t.string "name", null: false
    t.string "recurrence_rule"
    t.datetime "scheduled_at"
    t.datetime "started_at"
    t.json "stats", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.string "timezone", default: "UTC", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "status"], name: "index_email_send_activities_on_customer_id_and_status"
    t.index ["email_template_id"], name: "index_email_send_activities_on_email_template_id"
    t.index ["status", "claimed_at"], name: "index_email_send_activities_on_status_and_claimed_at"
    t.index ["status", "scheduled_at"], name: "index_email_send_activities_on_status_and_scheduled_at"
  end

  create_table "payment_merchant_accounts", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "credentials"
    t.integer "customer_id", null: false
    t.string "merchant_id", null: false
    t.string "mode", default: "sandbox", null: false
    t.string "notify_url_override"
    t.string "provider", null: false
    t.string "status", default: "disabled", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "provider", "mode"], name: "idx_payment_accounts_on_cust_prov_mode", unique: true
    t.index ["customer_id"], name: "index_payment_merchant_accounts_on_customer_id"
    t.index ["provider", "merchant_id"], name: "idx_payment_accounts_on_prov_mch", unique: true
  end

  create_table "payment_methods", force: :cascade do |t|
    t.string "brand"
    t.datetime "created_at", null: false
    t.integer "customer_id", null: false
    t.integer "exp_month"
    t.integer "exp_year"
    t.boolean "is_default", default: false, null: false
    t.string "last4"
    t.string "provider", null: false
    t.string "psp_customer_id"
    t.string "psp_payment_method_id", null: false
    t.string "status", default: "active", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["customer_id", "user_id"], name: "index_payment_methods_on_customer_id_and_user_id"
    t.index ["provider", "psp_payment_method_id"], name: "index_payment_methods_on_provider_and_psp_payment_method_id", unique: true
  end

  create_table "payment_orders", force: :cascade do |t|
    t.decimal "amount", precision: 12, scale: 2, null: false
    t.text "body"
    t.datetime "created_at", null: false
    t.string "currency", default: "CNY", null: false
    t.integer "customer_id", null: false
    t.datetime "expires_at"
    t.string "external_ref", null: false
    t.json "metadata", default: {}, null: false
    t.datetime "paid_at"
    t.string "status", default: "pending", null: false
    t.string "subject", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "external_ref"], name: "index_payment_orders_on_customer_id_and_external_ref", unique: true
    t.index ["customer_id"], name: "index_payment_orders_on_customer_id"
    t.index ["status"], name: "index_payment_orders_on_status"
  end

  create_table "payment_refunds", force: :cascade do |t|
    t.decimal "amount", precision: 12, scale: 2, null: false
    t.datetime "created_at", null: false
    t.integer "customer_id", null: false
    t.datetime "failed_at"
    t.string "out_refund_no", null: false
    t.integer "payment_id", null: false
    t.string "psp_refund_id"
    t.json "raw_notify", default: {}, null: false
    t.string "reason"
    t.datetime "requested_at"
    t.string "status", default: "requested", null: false
    t.datetime "succeeded_at"
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_payment_refunds_on_customer_id"
    t.index ["out_refund_no"], name: "index_payment_refunds_on_out_refund_no", unique: true
    t.index ["payment_id"], name: "index_payment_refunds_on_payment_id"
  end

  create_table "payment_subscriptions", force: :cascade do |t|
    t.decimal "amount", precision: 12, scale: 2, null: false
    t.datetime "cancelled_at"
    t.datetime "charge_claimed_at"
    t.datetime "created_at", null: false
    t.string "currency", default: "cny", null: false
    t.integer "customer_id", null: false
    t.string "cycle", null: false
    t.string "external_ref", null: false
    t.datetime "next_charge_at"
    t.integer "payment_method_id"
    t.string "plan_name", null: false
    t.string "provider", null: false
    t.string "psp_agreement_id"
    t.datetime "signed_at"
    t.string "status", default: "pending_sign", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "external_ref"], name: "index_payment_subscriptions_on_customer_id_and_external_ref", unique: true
    t.index ["customer_id"], name: "index_payment_subscriptions_on_customer_id"
    t.index ["payment_method_id"], name: "index_payment_subscriptions_on_payment_method_id"
    t.index ["provider", "psp_agreement_id"], name: "index_payment_subscriptions_on_provider_and_psp_agreement_id", unique: true, where: "psp_agreement_id IS NOT NULL"
  end

  create_table "payment_webhook_events", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "customer_id"
    t.string "event_type"
    t.json "payload", default: {}, null: false
    t.datetime "processed_at"
    t.string "provider", null: false
    t.string "psp_event_id", null: false
    t.string "signing_merchant_id"
    t.string "status", default: "received", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_payment_webhook_events_on_customer_id"
    t.index ["provider", "psp_event_id"], name: "idx_payment_webhook_events_on_provider_and_event", unique: true
  end

  create_table "payments", force: :cascade do |t|
    t.decimal "amount", precision: 12, scale: 2, null: false
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.integer "customer_id", null: false
    t.text "failure_reason"
    t.string "flow", null: false
    t.string "handoff_token"
    t.string "out_trade_no", null: false
    t.datetime "paid_at"
    t.integer "payment_order_id", null: false
    t.json "prepay_payload", default: {}, null: false
    t.string "provider", null: false
    t.string "psp_transaction_id"
    t.json "raw_notify", default: {}, null: false
    t.string "status", default: "created", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id"
    t.index ["customer_id"], name: "index_payments_on_customer_id"
    t.index ["out_trade_no"], name: "index_payments_on_out_trade_no", unique: true
    t.index ["payment_order_id"], name: "index_payments_on_payment_order_id"
    t.index ["provider", "psp_transaction_id"], name: "index_payments_on_provider_and_psp_transaction_id"
    t.index ["user_id"], name: "index_payments_on_user_id"
  end

  create_table "sms_credentials", force: :cascade do |t|
    t.string "access_key_id", null: false
    t.text "access_key_secret", null: false
    t.json "config", default: {}, null: false
    t.datetime "created_at", null: false
    t.string "mode", null: false
    t.string "provider", default: "aliyun", null: false
    t.string "status", default: "active", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "mode"], name: "index_sms_credentials_on_provider_mode", unique: true
  end

  create_table "sms_messages", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "customer_id", null: false
    t.datetime "delivered_at"
    t.string "failure_code"
    t.string "failure_message"
    t.string "idempotency_key"
    t.string "provider"
    t.json "raw_response", default: {}, null: false
    t.datetime "sent_at"
    t.integer "sms_template_id"
    t.string "status", default: "pending", null: false
    t.string "template_key", null: false
    t.string "to", null: false
    t.datetime "updated_at", null: false
    t.json "vars", default: {}, null: false
    t.string "vendor_message_id"
    t.index ["customer_id", "created_at"], name: "idx_sms_messages_daily_cap"
    t.index ["customer_id", "idempotency_key"], name: "idx_sms_messages_customer_idem", unique: true, where: "idempotency_key IS NOT NULL"
    t.index ["customer_id"], name: "index_sms_messages_on_customer_id"
    t.index ["sms_template_id"], name: "index_sms_messages_on_sms_template_id"
    t.index ["status"], name: "index_sms_messages_on_status"
    t.index ["to", "template_key", "created_at"], name: "idx_sms_messages_rate_limit"
    t.index ["vendor_message_id"], name: "index_sms_messages_on_vendor_message_id"
  end

  create_table "sms_templates", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "description"
    t.string "key", null: false
    t.json "provider_template_codes", default: {}, null: false
    t.string "status", default: "active", null: false
    t.datetime "updated_at", null: false
    t.json "variables", default: [], null: false
    t.index ["key"], name: "index_sms_templates_on_key", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.datetime "confirmation_sent_at"
    t.string "confirmation_token"
    t.datetime "confirmed_at"
    t.datetime "created_at", null: false
    t.datetime "current_sign_in_at"
    t.string "current_sign_in_ip"
    t.integer "customer_id", null: false
    t.string "email", null: false
    t.string "encrypted_password", default: "", null: false
    t.integer "failed_attempts", default: 0, null: false
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.datetime "last_otp_at"
    t.datetime "last_sign_in_at"
    t.string "last_sign_in_ip"
    t.string "locale"
    t.datetime "locked_at"
    t.boolean "otp_required_for_login", default: false, null: false
    t.string "otp_secret"
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.integer "sign_in_count", default: 0, null: false
    t.string "sign_in_token"
    t.datetime "sign_in_token_sent_at"
    t.integer "status", default: 0, null: false
    t.string "unconfirmed_email"
    t.string "unlock_token"
    t.datetime "updated_at", null: false
    t.index "LOWER(email)", name: "index_users_on_lower_email", unique: true
    t.index ["confirmation_token"], name: "index_users_on_confirmation_token", unique: true
    t.index ["customer_id"], name: "index_users_on_customer_id"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["sign_in_token"], name: "index_users_on_sign_in_token", unique: true
    t.index ["status"], name: "index_users_on_status"
    t.index ["unlock_token"], name: "index_users_on_unlock_token", unique: true
  end

  add_foreign_key "billing_plan_limits", "billing_plans"
  add_foreign_key "payment_merchant_accounts", "customers"
  add_foreign_key "payment_orders", "customers"
  add_foreign_key "payment_refunds", "customers"
  add_foreign_key "payment_refunds", "payments"
  add_foreign_key "payment_subscriptions", "customers"
  add_foreign_key "payment_subscriptions", "payment_methods"
  add_foreign_key "payments", "customers"
  add_foreign_key "payments", "payment_orders"
  add_foreign_key "payments", "users"
  add_foreign_key "sms_messages", "customers"
  add_foreign_key "sms_messages", "sms_templates"
  add_foreign_key "users", "customers"
end
