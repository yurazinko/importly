class AddMissingIndexesToImports < ActiveRecord::Migration[8.0]
  def change
    add_index :import_rows, [:import_id, :row_number]
    add_index :imports, :status
  end
end
