class CreateCampaigns < ActiveRecord::Migration[8.0]
  def change
    create_table :campaigns do |t|
      t.string :slug

      t.timestamps
    end
    add_index :campaigns, :slug, unique: true
  end
end
