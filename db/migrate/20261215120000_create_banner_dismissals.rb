# frozen_string_literal: true

class CreateBannerDismissals < ActiveRecord::Migration[8.1]
  def up
    create_table :banner_dismissals do |t|
      t.references :customer, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :banner_key, limit: 100, null: false
      t.datetime :expires_at
      t.timestamps
    end

    add_index :banner_dismissals, [ :customer_id, :user_id, :banner_key ],
              unique: true, name: "index_banner_dismissals_unique"

    # Old rows only had created_at; reuse it for updated_at on the copy.
    execute <<~SQL.squish
      INSERT INTO banner_dismissals (customer_id, user_id, banner_key, expires_at, created_at, updated_at)
      SELECT customer_id, user_id, 'platform_announcements-' || platform_announcement_id, NULL, created_at, created_at
      FROM platform_announcement_dismissals
    SQL

    drop_table :platform_announcement_dismissals
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
