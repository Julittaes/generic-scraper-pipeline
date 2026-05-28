# frozen_string_literal: true

require "csv"

# Writes all Candidate records to an IO-like object as CSV.
class CandidatesCsvExportService
  COLUMNS = %w[display_name phone email job_title apply_date resume_url].freeze

  class << self
    def call(io)
      csv = CSV.new(io)
      csv << COLUMNS
      Candidate.order(apply_date: :desc, id: :desc).each do |c|
        csv << COLUMNS.map { |col| c.public_send(col) }
      end
    end
  end
end
