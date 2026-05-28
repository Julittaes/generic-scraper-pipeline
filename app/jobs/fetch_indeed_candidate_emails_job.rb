# frozen_string_literal: true

# Enriches existing Candidate records with email and job_title.
# Email is extracted from the candidate's resume first (real address); the
# Indeed aliased email is used as a fallback when the resume has none.
# Safe to re-run — fully-enriched candidates are skipped.
class FetchIndeedCandidateEmailsJob < ApplicationJob
  queue_as :default

  def perform
    candidates = Candidate.where.not(legacy_id: nil)
                          .where("email IS NULL OR job_title IS NULL")
    total      = candidates.count

    if total.zero?
      Rails.logger.info("[FetchIndeedCandidateEmailsJob] No candidates need enrichment.")
      return
    end

    Rails.logger.info("[FetchIndeedCandidateEmailsJob] Enriching #{total} candidates.")
    updated = 0

    candidates.in_batches(of: 200) do |batch|
      legacy_ids = batch.pluck(:legacy_id).compact
      email_map  = IndeedCandidateEmailFetcherService.call(legacy_ids: legacy_ids)
      next if email_map.empty?

      # Load email + resume data for the candidates Indeed returned results for.
      resume_by_uuid = Candidate.where(external_id: email_map.keys)
                                .select(:external_id, :email, :resume_body, :resume_txt_url)
                                .index_by(&:external_id)

      email_map.each do |submission_uuid, data|
        candidate = resume_by_uuid[submission_uuid]
        attrs     = {}

        # Only fill email if not already set — the main fetch now captures the real
        # email from profile.contact.email; fall back to resume text then aliased email.
        unless candidate&.email.present?
          resume_email = ResumeEmailExtractorService.call(
            resume_body:    candidate&.resume_body,
            resume_txt_url: candidate&.resume_txt_url
          )
          attrs[:email] = resume_email.presence || data["email"]
        end

        attrs[:job_title] = data["job_title"] if data["job_title"].present?

        next if attrs.empty?

        rows = Candidate.where(external_id: submission_uuid).update_all(attrs)
        updated += rows
      end
    end

    Rails.logger.info("[FetchIndeedCandidateEmailsJob] Done. Updated #{updated}/#{total} candidates.")
  rescue IndeedCandidateEmailFetcherService::Error => e
    Rails.logger.error("[FetchIndeedCandidateEmailsJob] #{e.message}")
    raise
  end
end
