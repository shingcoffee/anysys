class RemoveConstantNameUniqueness < ActiveRecord::Migration[8.1]
  def change
    remove_index :constants, [:customer_id, :name], unique: true, where: "customer_id IS NOT NULL",
                 name: "index_constants_on_customer_id_and_name_for_customer_specific"
    remove_index :constants, :name, unique: true, where: "customer_id IS NULL",
                 name: "index_constants_on_name_for_shared"
  end
end
