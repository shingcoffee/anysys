# frozen_string_literal: true

class CreatePageSkeletons < ActiveRecord::Migration[8.1]
  def change
    create_table :page_skeletons do |t|
      t.string :key, null: false
      t.string :name, null: false
      t.text :description
      t.string :source_style
      t.string :category, null: false, default: "general"
      t.string :frame, null: false, default: "auto"
      t.json :tokens, null: false, default: {}
      t.integer :position, null: false, default: 0
      t.boolean :archived, null: false, default: false
      t.timestamps
    end
    add_index :page_skeletons, :key, unique: true

    add_column :entity_domains, :page_skeleton_key, :string
  end
end
