# frozen_string_literal: true

class RebuildSupportTicketsForZammad < ActiveRecord::Migration[8.1]
  def up
    execute "DELETE FROM active_storage_attachments WHERE record_type = 'SupportTicketMessage'"
    drop_table :support_ticket_messages

    remove_foreign_key :support_ticket_reads, :support_tickets
    execute "DELETE FROM support_ticket_reads"
    drop_table :support_tickets

    create_table :support_tickets do |t|
      t.integer :customer_id, null: false
      t.bigint :user_id, null: false
      t.bigint :zammad_ticket_id, null: false, index: { unique: true }
      t.string :number, null: false
      t.string :title, null: false
      t.string :state, null: false
      t.datetime :last_article_at, null: false
      t.datetime :last_agent_article_at
      t.datetime :zammad_updated_at
      t.timestamps
    end
    add_index :support_tickets, [ :customer_id, :last_article_at ]
    add_foreign_key :support_tickets, :customers, on_delete: :cascade
    add_foreign_key :support_tickets, :users, on_delete: :cascade
    add_foreign_key :support_ticket_reads, :support_tickets, on_delete: :cascade

    create_table :support_zammad_organizations do |t|
      t.integer :customer_id, null: false, index: { unique: true }
      t.bigint :zammad_organization_id, null: false, index: { unique: true }
      t.timestamps
    end
    add_foreign_key :support_zammad_organizations, :customers, on_delete: :cascade

    create_table :support_zammad_users do |t|
      t.integer :customer_id, null: false, index: true
      t.bigint :user_id, null: false, index: { unique: true }
      t.bigint :zammad_user_id, null: false, index: { unique: true }
      t.timestamps
    end
    add_foreign_key :support_zammad_users, :customers, on_delete: :cascade
    add_foreign_key :support_zammad_users, :users, on_delete: :cascade

    create_table :support_zammad_settings do |t|
      t.string :base_url
      t.string :callback_base_url
      t.string :group_name, null: false, default: "Users"
      t.text :api_token
      t.text :webhook_secret
      t.bigint :zammad_webhook_id
      t.bigint :zammad_trigger_id
      t.timestamps
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
