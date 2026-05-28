# frozen_string_literal: true

require "digest"

# Fetches raw GraphQL pages from Indeed and stores each one as a ScrapedPage
# (disk or S3 via ScraperObjectStore). Parsing happens automatically afterwards
# via ParseScrapedPagesJob.
#
# Incremental: uses the most recent apply_date already in the DB as CREATEDAFTER
# so only new candidates are fetched. On first run, falls back to
# INDEED_CREATED_AFTER_MS (env var) or 1 year ago.
#
# Safe to run manually at any time — idempotent (duplicate pages are skipped).
class FetchIndeedCandidatesJob < ApplicationJob
  queue_as :default

  INDEED_URL_PREFIX = "indeed-graphql://candidates"

  def perform(force: false)
    if force
      deleted = ScrapedPage.where("url LIKE ?", "#{INDEED_URL_PREFIX}%").delete_all
      Rails.logger.info("[FetchIndeedCandidatesJob] Force re-fetch: deleted #{deleted} existing Indeed scraped page(s).")
    end

    created_after_ms = force ? IndeedConfig.created_after_ms : incremental_created_after_ms
    Rails.logger.info("[FetchIndeedCandidatesJob] Starting — force=#{force} created_after_ms=#{created_after_ms} (#{Time.at(created_after_ms / 1000).utc})")

    stored = 0

    IndeedGraphqlFetcherService.call(created_after_ms: created_after_ms) do |raw_body, offset|
      checksum = Digest::SHA256.hexdigest(raw_body)
      url      = "#{INDEED_URL_PREFIX}?offset=#{offset}"

      # Skip pages we already have with identical content (idempotent re-runs)
      if ScrapedPage.exists?(url: url, checksum: checksum)
        Rails.logger.info("[FetchIndeedCandidatesJob] Skipping unchanged page at offset=#{offset}")
        next
      end

      key, size = ScraperObjectStore.put(raw_body, content_type: "application/json")
      ScrapedPage.create!(
        url:          url,
        http_status:  200,
        s3_key:       key,
        content_type: "application/json",
        byte_size:    size,
        checksum:     checksum,
        fetched_at:   Time.current,
        parse_status: :pending
      )
      stored += 1
    end

    Rails.logger.info("[FetchIndeedCandidatesJob] Stored #{stored} new page(s).")

    if stored > 0
      Rails.logger.info("[FetchIndeedCandidatesJob] Enqueuing ParseScrapedPagesJob.")
      ParseScrapedPagesJob.perform_later
    else
      Rails.logger.info("[FetchIndeedCandidatesJob] No new pages — skipping parse.")
    end
  rescue IndeedGraphqlFetcherService::Error => e
    Rails.logger.error("[FetchIndeedCandidatesJob] #{e.message}")
    raise
  end

  private

  # Use the latest apply_date we already have so we only ask Indeed for newer ones.
  # Falls back to INDEED_CREATED_AFTER_MS env var, then 1 year ago.
  def incremental_created_after_ms
    latest = Candidate.where.not(apply_date: nil).maximum(:apply_date)
    return IndeedConfig.created_after_ms if latest.nil?

    # Subtract 1 hour buffer to avoid missing candidates at the boundary
    ((latest - 1.hour).to_i * 1000)
  end
end
