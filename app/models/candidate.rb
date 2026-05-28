# frozen_string_literal: true

class Candidate < ApplicationRecord
  validates :external_id, presence: true, uniqueness: true
end
