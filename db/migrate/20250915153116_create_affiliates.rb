class CreateAffiliates < ActiveRecord::Migration[8.0]
  def change
    create_table :affiliates do |t|
      t.references :campaign, null: false, foreign_key: true
      t.string :first_name
      t.string :last_name
      t.string :email
      t.string :website_url
      t.decimal :commissions_total, default: 0

      t.timestamps
    end
    add_index :affiliates, [ :campaign_id, :email ], unique: true
  end
end
