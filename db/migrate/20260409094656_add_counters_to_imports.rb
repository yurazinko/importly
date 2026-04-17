class AddCountersToImports < ActiveRecord::Migration[8.0]
  def change
    add_column :imports, :total_rows_count, :integer, default: 0, null: false
    add_column :imports, :success_rows_count, :integer, default: 0, null: false
    add_column :imports, :failed_rows_count, :integer, default: 0, null: false
  end
end
