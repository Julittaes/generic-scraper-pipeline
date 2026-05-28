# frozen_string_literal: true

class CreateCandidates < ActiveRecord::Migration[8.0]
  def change
    create_table :candidates do |t|
      t.string  :external_id,      null: false  # submissionUuid from Indeed
      t.string  :display_name
      t.string  :phone
      t.string  :email                          # not in GraphQL response; reserved for future enrichment
      t.string  :resume_url                     # PDF download URL
      t.string  :resume_txt_url                 # plain-text download URL
      t.text    :resume_body                    # inline body for HTML/TXT resumes
      t.string  :job_title                      # most recent employment history title
      t.string  :company                        # most recent employment history company
      t.datetime :apply_date
      t.json    :metadata,         null: false, default: {}

      t.timestamps
    end

    add_index :candidates, :external_id, unique: true
    add_index :candidates, :apply_date
    add_index :candidates, :display_name
  end
end
