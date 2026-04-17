class CreateImportRows < ActiveRecord::Migration[8.0]
  def change
    create_table :import_rows do |t|
      t.references :import, null: false, foreign_key: true
      t.integer :row_number
      t.string :status
      t.text :error_message
      t.text :data

      t.timestamps
    end
  end
end
