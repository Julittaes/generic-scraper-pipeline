# frozen_string_literal: true

# Upserts Candidate records from parsed IndeedCandidateParserService rows.
class CandidateUpsertService
  class << self
    def call(rows)
      rows.each do |row|
        candidate = Candidate.find_or_initialize_by(external_id: row.external_id)
        candidate.legacy_id      = row.legacy_id      if row.legacy_id.present?
        candidate.display_name   = row.display_name   if row.display_name.present?
        candidate.phone          = row.phone          if row.phone.present?
        candidate.email          = row.email          if row.email.present?
        candidate.resume_url     = row.resume_url     if row.resume_url.present?
        candidate.resume_txt_url = row.resume_txt_url if row.resume_txt_url.present?
        candidate.resume_body    = row.resume_body    if row.resume_body.present?
        candidate.job_title      = row.job_title      if row.job_title.present?
        candidate.company        = row.company        if row.company.present?
        candidate.apply_date     = row.apply_date     if row.apply_date.present?
        candidate.metadata       = (candidate.metadata || {}).merge(row.metadata || {})
        candidate.save!
      end
    end
  end
end
