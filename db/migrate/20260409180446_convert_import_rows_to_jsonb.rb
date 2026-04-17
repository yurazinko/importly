class ConvertImportRowsToJsonb < ActiveRecord::Migration[8.0]
  def change
    change_column :import_rows, :data, :jsonb, using: 'data::jsonb'
  end
end
