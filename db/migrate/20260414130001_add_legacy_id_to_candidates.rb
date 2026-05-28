# frozen_string_literal: true

class AddLegacyIdToCandidates < ActiveRecord::Migration[8.0]
  def change
    add_column :candidates, :legacy_id, :string
    add_index  :candidates, :legacy_id
    add_index  :candidates, :email
  end
end
