# frozen_string_literal: true

# Parses raw match hashes returned by IndeedGraphqlFetcherService into
# normalised Row structs suitable for CandidateUpsertService.
class IndeedCandidateParserService
  Row = Struct.new(
    :external_id,
    :legacy_id,
    :display_name,
    :phone,
    :email,
    :resume_url,
    :resume_txt_url,
    :resume_body,
    :job_title,
    :company,
    :apply_date,
    :metadata,
    keyword_init: true
  )

  class << self
    def call(matches)
      matches.filter_map do |match|
        parse_match(match)
      rescue StandardError => e
        Rails.logger.warn("[IndeedCandidateParserService] skipping malformed match: #{e.class}: #{e.message}")
        nil
      end
    end

    private

    def parse_match(match)
      submission = match.dig("candidateSubmission") || {}
      data       = submission["data"] || {}
      # data can be a Hash or, for some candidate types, an Array — normalise
      data = data.is_a?(Hash) ? data : {}

      external_id = data["submissionUuid"].presence || submission["id"].presence
      return nil if external_id.blank?

      profile    = data["profile"] || {}
      resume     = data["resume"]  || {}
      metadata   = data["metadata"]
      meta_items = case metadata
                   when Hash  then Array(metadata["data"])
                   when Array then metadata.filter_map { |item|
                     next unless item.is_a?(Hash)
                     item.key?("jobTitle") || item.key?("company") ? item : item["data"]
                   }
                   else []
                   end

      # Most recent employment history entry (first item in the list)
      employment  = meta_items.find { |item| item["jobTitle"].present? || item["company"].present? } || {}

      apply_date  = parse_time(data["created"])

      Row.new(
        external_id:    external_id,
        legacy_id:      data["legacyID"].presence,
        display_name:   profile.dig("name", "displayName").presence,
        phone:          profile.dig("contact", "phoneNumber").presence,
        email:          profile.dig("contact", "email").presence,
        resume_url:     resume["downloadUrl"].presence,
        resume_txt_url: resume["txtDownloadUrl"].presence,
        resume_body:    resume["body"].presence,
        job_title:      employment["jobTitle"].presence,
        company:        employment["company"].presence,
        apply_date:     apply_date,
        metadata:       {
          "candidate_id"   => data.dig("candidateIdentity", "candidateId"),
          "submission_id"  => submission["id"],
          "resume_type"    => resume["__typename"]
        }.compact
      )
    end

    def parse_time(value)
      return nil if value.blank?

      # Indeed returns created as milliseconds Unix timestamp or ISO-8601 string
      if value.is_a?(Numeric) || value.to_s.match?(/\A\d+\z/)
        Time.at(value.to_i / 1000.0).utc
      else
        Time.parse(value.to_s).utc
      end
    rescue ArgumentError, TypeError
      nil
    end
  end
end
