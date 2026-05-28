class CreateJobListings < ActiveRecord::Migration[8.0]
  def change
    create_table :job_listings do |t|
      t.string :external_id, null: false
      t.string :title
      t.string :company
      t.string :location
      t.string :detail_url
      t.references :scraped_page, foreign_key: true, null: true
      t.json :metadata, null: false, default: {}
      t.datetime :first_seen_at, null: false
      t.datetime :last_seen_at, null: false

      t.timestamps
    end

    add_index :job_listings, :external_id, unique: true
    add_index :job_listings, :last_seen_at
  end
end
