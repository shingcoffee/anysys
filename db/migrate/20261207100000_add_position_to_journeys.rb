class AddPositionToJourneys < ActiveRecord::Migration[8.1]
  def change
    add_column :journeys, :position, :integer, null: false, default: 0
    add_index :journeys, [:entity_domain_id, :position]

    reversible do |direction|
      direction.up do
        execute <<~SQL.squish
          UPDATE journeys SET position = (
            SELECT COUNT(*) FROM journeys AS earlier
            WHERE earlier.entity_domain_id = journeys.entity_domain_id AND earlier.id <= journeys.id
          )
        SQL
      end
    end
  end
end
