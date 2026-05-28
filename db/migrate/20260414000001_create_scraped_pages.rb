class CreateScrapedPages < ActiveRecord::Migration[8.0]
  def change
    create_table :scraped_pages do |t|
      t.string :url, null: false
      t.integer :http_status
      t.string :s3_key, null: false
      t.string :content_type
      t.integer :byte_size
      t.string :checksum
      t.datetime :fetched_at, null: false
      t.string :parse_status, null: false, default: "pending"
      t.text :error_message

      t.timestamps
    end

    add_index :scraped_pages, :parse_status
    add_index :scraped_pages, :fetched_at
    add_index :scraped_pages, [ :url, :checksum ]
  end
end
