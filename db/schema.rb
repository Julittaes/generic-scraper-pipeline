# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2026_04_14_130001) do
  create_table "candidates", force: :cascade do |t|
    t.string "external_id", null: false
    t.string "display_name"
    t.string "phone"
    t.string "email"
    t.string "resume_url"
    t.string "resume_txt_url"
    t.text "resume_body"
    t.string "job_title"
    t.string "company"
    t.datetime "apply_date"
    t.json "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "legacy_id"
    t.index ["apply_date"], name: "index_candidates_on_apply_date"
    t.index ["display_name"], name: "index_candidates_on_display_name"
    t.index ["email"], name: "index_candidates_on_email"
    t.index ["external_id"], name: "index_candidates_on_external_id", unique: true
    t.index ["legacy_id"], name: "index_candidates_on_legacy_id"
  end

  create_table "job_listings", force: :cascade do |t|
    t.string "external_id", null: false
    t.string "title"
    t.string "company"
    t.string "location"
    t.string "detail_url"
    t.integer "scraped_page_id"
    t.json "metadata", default: {}, null: false
    t.datetime "first_seen_at", null: false
    t.datetime "last_seen_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["external_id"], name: "index_job_listings_on_external_id", unique: true
    t.index ["last_seen_at"], name: "index_job_listings_on_last_seen_at"
    t.index ["scraped_page_id"], name: "index_job_listings_on_scraped_page_id"
  end

  create_table "scraped_pages", force: :cascade do |t|
    t.string "url", null: false
    t.integer "http_status"
    t.string "s3_key", null: false
    t.string "content_type"
    t.integer "byte_size"
    t.string "checksum"
    t.datetime "fetched_at", null: false
    t.string "parse_status", default: "pending", null: false
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fetched_at"], name: "index_scraped_pages_on_fetched_at"
    t.index ["parse_status"], name: "index_scraped_pages_on_parse_status"
    t.index ["url", "checksum"], name: "index_scraped_pages_on_url_and_checksum"
  end

  add_foreign_key "job_listings", "scraped_pages"
end
