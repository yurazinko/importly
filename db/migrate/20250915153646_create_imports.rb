class CreateImports < ActiveRecord::Migration[8.0]
  def change
    create_table :imports do |t|
      t.string :filename
      t.string :status
      t.datetime :processed_at

      t.timestamps
    end
  end
end
